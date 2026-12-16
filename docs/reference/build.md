# 从零复现：方法论

[← 返回 README](../../README.md) · [安装与刷写](../getting-started/install.md) · [兼容性](compatibility.md) · [许可与来源](notice.md)

这份文档不是"照着敲命令"，而是把**为什么这么做**讲清楚，换一台设备也能照此流程走。
本机具体命令见仓库根目录的 [`scripts/`](../../scripts/)。下文提到脚本路径时，均以仓库（或完整包解压后的）根目录为起点。

> [!NOTE]
> [`scripts/build-kernel.sh`](../../scripts/build-kernel.sh) 是**原始构建环境的记录**，不是一键即用的通用安装器：它默认使用 `/mnt/d/tb371fc-droidspaces` 下的源码压缩包、boot 备份与固件目录，并依赖上游树里的 `tb371fc/config-v2.2.txt`。用之前请按你自己的目录调整 `ROOT`、`BASE_BOOT`、`SRC_TARBALL`、`FW_SRC` 等变量。它构建的是内核与 variant D；v1.1 的 APatch 镜像还需要按 [迁移记录](apatch-migration.md) 用 `kptools` 把 KernelPatch 与**原厂 ramdisk** 打包。最终出货配置是 [`configs/config-penoff.txt`](../../configs/config-penoff.txt)，其中的 `CONFIG_EXTRA_FIRMWARE_DIR` 也要改成你自己的固件目录。

---

## 1. 先确定"要什么"，再动内核

1. 读 Droidspaces 官方内核要求：<https://www.droidspaces.org/docs/kernel-configuration.html>，
   注意区分 **MUST HAVE**（容器起不来）与 **RECOMMENDED / OPTIONAL**（功能增强）。
2. 在设备上**实测**缺什么，而不是猜：

```bash
adb shell su -c "zcat /proc/config.gz" > device.config     # 内核配置
adb shell su -c "uname -a; getconf PAGE_SIZE"              # 版本 / 页大小
adb shell su -c "ls /vendor/lib/modules; cat /proc/modules" # 厂商模块
adb shell su -c "getprop ro.board.platform ro.soc.model ro.boot.slot_suffix ro.boot.flash.locked"
```

3. 写一张"缺口表"：必需项缺哪些、可选项缺哪些。不要一上来全开。

> 经验：Android 常见缺 `PID_NS`、`IPC_NS`、`POSIX_MQUEUE`、`SYSVIPC`、`DEVTMPFS`。
> 其中 `IPC_NS` 只依赖 `(SYSVIPC || POSIX_MQUEUE)`——**开 `POSIX_MQUEUE` 就能满足
> `IPC_NS`，不一定非要 `SYSVIPC`**。这一点直接影响后面的 ABI 与兼容矩阵决策。

## 2. 判断 GKI / 非 GKI，决定"能不能改配置"

```bash
adb shell su -c "zcat /proc/config.gz | grep -E 'CONFIG_MODVERSIONS|CONFIG_MODULE_SIG_FORCE|CONFIG_KABI'"
```

- **GKI（5.4+，有 KABI 预留）**：改 `task_struct` 的选项会移动 ABI，厂商模块拒绝加载 →
  必须用 kABI 补丁把字段塞进预留 padding，或干脆不改。
- **非 GKI（≤4.19，本机）**：没有 KABI 预留；`CONFIG_MODVERSIONS=y` +
  `CONFIG_MODULE_SIG_FORCE=y` 时，厂商模块按**出厂源码+厂商私钥**签名。

**关键判断**：如果拿不到"与出厂内核逐提交一致"的源码，就不要在原厂树上改配置后重编——
符号 CRC 与签名信任都会断，显示/音频/WiFi 模块全挂。

**本机的解法**：选一棵"把驱动全部内建"的社区树，让 Android 不再依赖 `/vendor` 预编译模块，
从而绕开 ABI/签名约束。代价是 `/vendor` 模块不再加载（日志会有
`disagrees about version of symbol module_version`，属预期）。

## 3. 找"足够可信"的源码，并如实记录缺口

检查清单：

- 设备厂商是否公开对应源码（联想 Open Source Portal / GPL 申索 issue）；
- 社区树基于哪个官方包、覆盖到哪个版本（本机：基于 TB-Q706F GPL 包 + 完整 bring-up，
  再把 linux-stable 从 4.19.157 合并到 4.19.325）；
- 工具链：出厂 banner 里的 clang 版本能不能拿到？拿不到就用社区验证过的版本，
  并把"不是逐字节一致"写进文档；
- 记录**精确提交号**，而不是"main 分支"。

## 4. 编译环境

WSL2 Ubuntu（或原生 Linux）+ 交叉工具链：

```bash
sudo apt install build-essential libssl-dev libelf-dev flex bison bc cpio unzip \
  device-tree-compiler lz4 zstd kmod gcc-aarch64-linux-gnu binutils-aarch64-linux-gnu \
  clang llvm lld rsync
```

内存不足时先加 swap，再降 `-j`（`clang: unable to execute command: Hangup` 多半是 OOM）。

## 5. 三个"一定会踩"的坑

1. **配置里残留作者本机绝对路径**：`CONFIG_EXTRA_FIRMWARE_DIR="/home/xxx/..."`。
   改成自己的目录，并从设备 `/vendor/firmware/` 提取对应固件（用 `adb pull`，
   不要用 `adb shell cat`——会把二进制按文本换行破坏）。
2. **tarball 里的绝对符号链接**：社区仓库常用 `ln -s /home/author/...`，
   打包成 tarball 后变断链。用脚本扫描 `-type l ! -exec test -e {} \;`，
   映射回仓库内相对路径。
3. **后台构建被杀**：`wsl bash -c "make ... &"` 在会话结束时收到 SIGHUP。
   用 `setsid`/`nohup` 脱离终端，或把构建放在受管后台作业里。

## 6. 配置策略：三个版本，逐个验证

不要一次到位。按"基线 → 全量 → 收敛"三步走：

| 版本 | 配置 | 目的 |
|---|---|---|
| 基线 | 仓库出货配置原样 | 证明工具链/源码/打包链路可行 |
| 全量 | + 官方列表全部选项 | 证明功能齐全，暴露冲突 |
| 收敛 | 去掉与系统策略冲突的项 | 日常可用版本 |

本机的"冲突"是：
**AOSP 的 `compatibility_matrix.5.xml` 明确要求 `CONFIG_SYSVIPC=n`、`CONFIG_IP6_NF_NAT=n`**。
开了这两个，`VintfObject.verify()` 失败 → 每次开机弹
"您的设备内部出现了问题"。定位方法：

```bash
adb logcat -b all -d | grep -E "Vendor interface is incompatible|fingerprint is not consistent"
# 从 /system/etc/vintf/compatibility_matrix.*.xml 提取 <kernel><config> 要求，
# 与设备 /proc/config.gz 逐条比对，差异就是根因
```

## 7. 打包：只换 kernel，其余逐字节保留

boot header v2 + 4K 页：header 之后依次是 kernel、ramdisk、second，然后是高通追加的
DTB 尾巴。用 [`scripts/repack-boot.py`](../../scripts/repack-boot.py)（或自己写 30 行）以**设备自己的 boot.img** 为基底，
只替换 kernel，保留：

- header 其余字段、cmdline、id
- ramdisk（**保留与你所用 Root 路线匹配的 ramdisk**：v1.1 APatch 内置镜像使用原厂 ramdisk，
  v1.0 legacy 的 Magisk 镜像使用已打 Magisk 补丁的 ramdisk；丢错就丢 Root）
- DTB 表（换了 DTB 可能直接不开机）

打包后做结构化 diff（[`scripts/diff-boot.py`](../../scripts/diff-boot.py)），确认只有 `kernel_size` 与 kernel 变了。

## 8. 刷写前的四道闸门

1. **备份并校验**：`dd` 出 boot_b，设备端 `sha256sum` 与本地一致；
2. **回读能力**：确认 fastboot 可用、分区大小与镜像一致（本机 0x6000000）；
3. **临时启动**：若 `fastboot boot` 支持，先临时启动测；本机不支持（`unknown command`），
   所以只能刷写，必须依赖备份；
4. **镜像结构 diff**：确认没顺带改 dtbo/vbmeta/cmdline。

## 9. 刷写后验证（顺序很重要）

```bash
adb shell getprop sys.boot_completed        # 1. 真的开机了
adb shell uname -a                          # 2. 跑的是新内核
adb shell su -c "id; getenforce"            # 3. root / SELinux
adb shell su -c "dd if=/dev/block/by-name/boot_b bs=1M | sha256sum"  # 4. 回读一致
adb shell su -c "zcat /proc/config.gz" | diff - 本机配置   # 5. 配置真的生效
adb shell su -c "dmesg | grep -icE 'BUG:|Oops|panic'"
```

再跑 Droidspaces 自己的检查与**独立**测试容器（不要碰用户已有容器）：

```bash
droidspaces check
droidspaces start -n test -r /data/local/tmp/alpine --net=nat
droidspaces --name=test run -- cat /etc/alpine-release
droidspaces --name=test run -- sh -c 'udhcpc -i eth0 -q -n; ping -c2 223.5.5.5'
droidspaces stop --name=test
```

## 10. 出问题时的定位顺序

1. **看症状属于哪一层**：无法开机 / 开机但黑屏 / 开机但某功能坏 / 容器起不来；
2. **用"解绑/停服务"隔离**：例如输入/电源类异常，先 `unbind` 可疑驱动；
3. **对照组**：刷回出厂 boot，确认问题是否随内核出现；
4. **不要用关闭安全机制来掩盖**（SELinux permissive、关模块签名、关 verity），
   那会把"兼容性问题"变成"看不见的随机崩溃"。

本机案例：手写笔反复重连 + 无法息屏 → `unbind ctn730` 后息屏立刻恢复 →
定位为社区树逆向重建的 ctn730 状态机回归 → 关闭该驱动（保留书写通路）。
完整记录见[手写笔反复重连与息屏事故](../troubleshooting/pen-suspend.md)。

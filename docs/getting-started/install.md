# 安装与刷写：TB371FC Droidspaces 内核（v1.1 推荐 APatch）

[← 返回 README](../../README.md) · [5 分钟快速开始](quick-start.md) · [APatch Root 全流程](root-apatch.md) · [FAQ](faq.md)

> 本文面向 **Lenovo TB371FC（小新 Pad Pro 12.7 2023，SM8250）**，固件必须是  
> `TB371FC_CN_OPEN_USER_Q00028.1_U_ZUI_16.0.474_ST_241129`（ZUI 16.0.474）。  
> 以下命令都从**完整包解压后的根目录**（包含 `images/`、`scripts/`）运行。  
> 全程只写 `boot_b`，不修改其它分区、不清数据、不重新锁 bootloader。

## 0. 先选对镜像

| 镜像 | 给谁用 | 说明 |
|---|---|---|
| [`boot-APatch-4.19.325.img`](https://github.com/usre13243296/tb371fc-droidspaces/releases/download/v1.1/boot-APatch-4.19.325.img) | **推荐，默认选择** | 适配内核 + 原厂 ramdisk + KernelPatch 0.14.0；初始超级密钥 `droidspaces123`，刷完必须修改。 |
| [`boot-pure-4.19.325.img`](https://github.com/usre13243296/tb371fc-droidspaces/releases/download/v1.1/boot-pure-4.19.325.img) | 想自己设超级密钥 | 同内核、原厂 ramdisk、无 Root；用 APatch 管理器或 `kptools` 自行修补，见 [Root 指南 3.4 节](root-apatch.md#34-想用自己的超级密钥自行修补纯内核镜像)。 |
| [`boot-nopen-variantD.img`](https://github.com/usre13243296/tb371fc-droidspaces/releases/download/v1.0/boot-nopen-variantD.img) | 明确要继续用 Magisk 27 的人 | v1.0 legacy：同系列内核 + Magisk 27 ramdisk；Anland 需额外规避，见第 9 节。 |

完整包可从 [v1.1 Release](https://github.com/usre13243296/tb371fc-droidspaces/releases/tag/v1.1) 下载。只下载单个镜像时，请放入解压目录的 `images\` 中，或用脚本的 `-Image` 参数指向实际路径。

## 1. 准备

1. Windows 电脑安装 `adb` 与 `fastboot` 并加入 PATH；USB 连接平板，确认 `adb devices` 显示 `device`。
2. 平板已解锁 bootloader（`fastboot getvar unlocked` 返回 `unlocked: yes`），且当前系统仍是 ZUI 16.0.474。
3. 下载并解压完整包；保留 `images/`、`scripts/` 的相对位置。
4. 若设备已有 Root，按第 3 节先备份。**刚解锁 BL 且设备还没有任何 Root 时，`su` 不可用，设备内 `dd` 备份也无从执行**——请先看 [Root 指南](root-apatch.md#2-解锁后先确认设备状态--备份) 的首次安装说明，确认固件完全一致后再操作。

> [!WARNING]
> 解锁 bootloader 会清空全部数据；`fastboot boot` 在本机不可用，无法先临时启动测试。不同固件/机型的 DTB 与 ramdisk 不匹配时可能直接无法开机。不要跳过预检和备份。

## 2. 兼容性预检（只读）

```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\check-device.ps1
```

`check-device.ps1` 默认检查 `images\boot-APatch-4.19.325.img` 的 SHA-256，不会写入设备。检查其它镜像时加 `-Image`：

```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\check-device.ps1 -Image .\images\boot-pure-4.19.325.img
```

| 检查项 | 期望值 |
|---|---|
| 型号 | `TB371FC` |
| 固件 | `TB371FC_CN_OPEN_USER_Q00028.1_U_ZUI_16.0.474_ST_241129` |
| 页大小 | 4096 |
| `boot_b` 分区大小 | 100663296 字节（96 MiB） |
| bootloader | 已解锁（`ro.boot.flash.locked=0`） |
| 当前槽位 | `_b`（基于 b 槽打包；仍写 `boot_b`） |

也可手工读取：

```powershell
adb shell getprop ro.product.model
adb shell getprop ro.build.display.id
adb shell getconf PAGE_SIZE
adb shell getprop ro.boot.slot_suffix
adb shell getprop ro.boot.flash.locked
```

**通过标准：** 没有 `[FAIL]`，末尾显示 `预检通过`。任何一项不符就停止——不要用“先刷试试看”赌能开机。

## 3. 备份（必须，需已有 Root）

```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\backup-boot.ps1
```

脚本会把 `boot_b`、`boot_a`、`dtbo_b`、`vbmeta_b` 备份到 `backup\<时间>\`，并比较设备端 `sha256sum` 与电脑端 `Get-FileHash`。四项全为 `[ OK ]` 才算完成；保留整个目录，回滚就靠它。

手工备份 `boot_b`（PowerShell，设备上要有可用 `su`）：

```powershell
New-Item -ItemType Directory -Force .\backup | Out-Null
adb shell "su -c 'dd if=/dev/block/by-name/boot_b of=/data/local/tmp/boot_b.img bs=1M'"
adb pull /data/local/tmp/boot_b.img .\backup\boot_b-orig.img
adb shell "su -c 'sha256sum /data/local/tmp/boot_b.img'"
Get-FileHash .\backup\boot_b-orig.img -Algorithm SHA256
```

两边哈希必须一致。**不要跳过这一步**；`fastboot boot` 不可用时，备份是主要退路。

## 4. 刷入

### 4.1 推荐：一键脚本

```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\flash-boot.ps1
```

脚本默认 `images\boot-APatch-4.19.325.img`，自动按文件名匹配已知 SHA-256（APatch / pure / legacy 三个镜像均可），随后：

1. 重启到 bootloader；
2. `fastboot flash boot_b <镜像>`；
3. `fastboot reboot` 并等待开机；
4. 从设备回读 `boot_b` 的 SHA-256，与镜像比较。

**成功标准：** 输出 `回读校验通过`。自定义或未知文件名必须显式传入正确的 `-ExpectSha256`，否则脚本会拒绝刷入。

### 4.2 手工命令

```powershell
adb reboot bootloader
fastboot devices
fastboot flash boot_b .\images\boot-APatch-4.19.325.img
fastboot reboot
```

Linux / macOS 同理，把路径改为正斜杠即可：

```bash
adb reboot bootloader
fastboot flash boot_b images/boot-APatch-4.19.325.img
fastboot reboot
```

刷完先完成 [APatch 初始化与授权](root-apatch.md#3-推荐路线直接刷-apatch-镜像)：安装 APatch 11307 → 输入 `droidspaces123` → 确认/安装系统补丁为 Full → **立刻改超级密钥** → 运行 `apatch-anland-setup.sh` 并重启。

> 本镜像只写 `boot_b`，`boot_a` 不动。不要运行 `fastboot flashing lock` 或重新上锁。不要刷 `dtbo`、`vbmeta`，也不要用 `fastboot boot` 试启动。

## 5. 刷后验证

先确认真的开机、跑的是新内核：

```powershell
adb shell getprop sys.boot_completed   # 1
adb shell uname -r                     # 期望 4.19.325-perf+
adb shell "su -c 'id; getenforce'"     # uid=0(root)；Enforcing
```

APatch 路线额外看：

```powershell
adb shell "su -c 'ps -A | grep droidspaces'"
# 能看到 droidspaces daemon

adb shell "su -c 'droidspaces check'"
# [MUST HAVE] 全过；New mount API、IPv6 NAT 为 ✗ 是已知限制
```

如果走 legacy Magisk 路线，再检查 `adb shell "su -c 'magisk -V'"`（期望 27000）即可。

其它建议检查：

```powershell
adb shell "su -c 'dmesg | grep -c ctn730'"          # 期望 0（10 秒内无新增）
adb shell input keyevent 223
Start-Sleep -Seconds 5
adb shell dumpsys power | Select-String mWakefulness # 期望 Dozing
adb shell "su -c 'droidspaces check'"
```

打开 Droidspaces App 启动已有容器，再从 Anland 启动桌面，应看到 Plasma 且没有反复 Root 弹窗。更多逐项命令与预期结果见[兼容性矩阵](../reference/compatibility.md)。

## 6. 首次启动后会看到什么

- 解锁 BL 的设备可能显示启动警告，属正常现象；**不要因此重新锁 BL**。
- 日志出现 `disagrees about version of symbol module_layout` 属预期：驱动全部内建，`/vendor/lib/modules` 的旧签名模块不再加载。若硬件功能实际不可用，请记录日志并按 FAQ 排查，不要关闭 SELinux 或 verity 掩盖问题。
- 若开机出现“设备内部出现了问题”，通常说明刷的不是本项目兼容镜像或固件不符；立即回滚备份。

## 7. 回滚

任一步异常，或刷后无法正常开机：

```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\restore-boot.ps1
```

默认使用 `backup\` 下最新日期的 `boot_b.img`；也可以指定：

```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\restore-boot.ps1 -Image .\backup\20261216-120000\boot_b.img
```

手工回滚：

```powershell
adb reboot bootloader
fastboot flash boot_b .\backup\boot_b-orig.img
fastboot reboot
```

若 `boot_b` 完全无法启动：在 bootloader 中尝试 `fastboot --set-active=a` 切到另一槽，或重新刷入备份。`restore-boot.ps1` 只验证设备能重新被 ADB 看到并打印 `uname -a`，最终仍请确认能正常进入系统。

## 8. 常见安装问题

| 现象 | 先做什么 |
|---|---|
| `check-device.ps1` 报固件不符 | 停止。本包仅用于 ZUI 16.0.474；不要修改脚本绕过。 |
| 没有 root，无法备份或回读 | 已有 root 的话先修复 root；刚解锁无 root 时先读 [Root 指南](root-apatch.md) 的首次安装说明。回读校验需要 `su`，没有它脚本会报错。 |
| APatch 提示需要超级密钥 / 未安装 | 确认刷的是 APatch 镜像、管理器为 11307；初始密钥 `droidspaces123`，随后在设置中修改。 |
| Anland 报 `Socket Not Found` 或反复要 root | 检查是否已运行 `apatch-anland-setup.sh` 并重启；细节见 [Root 指南 3.3 与 FAQ](root-apatch.md#33-授权-app--装-selinux-规则模块)。 |
| 容器里 `ping` 不通 | 容器内先启动 DHCP，例如 Alpine：`udhcpc -i eth0`；再看 `ip -4 addr` 是否拿到地址。 |
| 手写笔能写但没电量/不能无线充电 | 预期取舍，见[手写笔事故记录](../troubleshooting/pen-suspend.md)。要配对新笔可临时刷回原厂 boot。 |
| Chrome 视频绿屏，或 Dolphin 右键卡 1–2 分钟 | 看[视频修复](../troubleshooting/video-green-screen.md)与[右键修复](../troubleshooting/ark-context-menu-hang.md)，不要先关闭 SELinux。 |

更多问答见 [FAQ](faq.md)。

## 9. Legacy：继续使用 Magisk（v1.0）

只有明确需要继续用 Magisk 时才走这条：

```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\check-device.ps1 -Image .\images\boot-nopen-variantD.img
# 备份成功后：
powershell -ExecutionPolicy Bypass -File .\scripts\flash-boot.ps1 -Image .\images\boot-nopen-variantD.img
```

- 该镜像使用 Magisk 27 ramdisk；开机后需要安装 Magisk 27 App（本仓库不再分发其 APK，请从 Magisk 官方发布页获取）。
- 若从 APatch 回退到 Magisk：确认 `/data/adb/magisk` 旧数据仍在，否则先重新安装 Magisk App 并按提示初始化；Anland 需要单独的 Magisk socket 规避模块。完整背景见 [Root 指南第 4 节](root-apatch.md#4-备选magisk-路线v10-legacy) 与 [迁移记录](../reference/apatch-migration.md)。
- Magisk 镜像的 SHA-256：`db159369cfc0e44a7f3cb635fc92b88c08191bb0f0510675a774c83361761bf9`。
- 不再推荐 KernelSU：`ksud` 用户态自举在本机失败，社区树 v2.3 也已放弃它。

## 相关文档

- [APatch Root 全流程](root-apatch.md)
- [FAQ](faq.md)
- [兼容性与验证矩阵](../reference/compatibility.md)
- [从零复现构建](../reference/build.md)
- [许可、来源与免责声明](../reference/notice.md)

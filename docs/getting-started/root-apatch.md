# Root 指南：解锁 BL → APatch → 刷入 TB371FC Droidspaces 内核

[← 返回 README](../../README.md) · [快速开始](quick-start.md) · [安装与刷写](install.md) · [FAQ](faq.md)

> 适用：Lenovo TB371FC（小新 Pad Pro 12.7 2023）+ ZUI 16.0.474（`TB371FC_CN_OPEN_USER_Q00028.1_U_ZUI_16.0.474_ST_241129`）。  
> 以下命令从**完整包解压后的根目录**运行。  
> 先回答最容易混淆的问题：**解锁 BL 之后可以直接刷推荐 APatch 镜像，不需要先装 Magisk/KernelSU。** 镜像里已经包含适配内核与 KernelPatch 0.14.0；你只需安装 APatch 管理器、输入初始密钥、安装系统补丁并授权。

## 0. 三种 Root 方案怎么选

| 方案 | 刷入的镜像 | 还要做什么 | 评价 |
|---|---|---|---|
| **APatch（推荐，默认）** | `images/boot-APatch-4.19.325.img` | 装 APatch 管理器 → 输入初始密钥 → 安装系统补丁 → 授权 App + 一条 SELinux 规则模块 | 已实测：Anland 桌面稳定，`su` 正常；**首次使用选这个** |
| APatch 自行修补 | `images/boot-pure-4.19.325.img` + APatch 管理器 | 在 APatch 里选「选择并修补一个文件」，用你自己的超级密钥 | 不想用镜像内置临时密钥时选 |
| Magisk（旧版 v1.0，legacy） | `images/boot-nopen-variantD.img` | 装 Magisk 27 App；Anland 需额外 socket 规避 + 关闭通知 | 能用，但为兼容 Anland 要做额外处理 |

**为什么不是 KernelSU：** 社区 `smith-dog/kernel-tb371fc` 在 v2.3（2026-12-13）已放弃 KernelSU（fork 停止维护、上游不再支持非 GKI），并迁移到 APatch/KernelPatch。本机实测 `ksu.ko` 可加载，但 `ksud` 用户态自举不工作（项目自带 kspatched 镜像也一样）。详细记录见 [Root 迁移记录](../reference/apatch-migration.md)。

## 1. 解锁 Bootloader（已解锁请跳到第 2 节）

> [!WARNING]
> **解锁会清空全部用户数据**（恢复出厂状态），并可能影响保修及部分支付/银行类检测。先备份照片、微信等数据。即使以后重新上锁，也可能留下解锁记录。

1. 设置 → 关于平板 → 连点「版本号」开启开发者选项；
2. 开发者选项里打开 **USB 调试** 和 **OEM 解锁**；
3. 电脑连 USB，确认 `adb devices` 能看到设备；
4. 进入 bootloader 并解锁：

```powershell
adb reboot bootloader
fastboot devices
fastboot flashing unlock
# 屏幕上出现确认提示时，用音量键选择解锁/确认，电源键确认
fastboot getvar unlocked
# 期望：unlocked: yes
fastboot reboot
```

如果 `fastboot flashing unlock` 返回 `unknown command`，说明该 bootloader 使用厂商解锁流程（例如 `fastboot oem unlock` 或需要厂商工具/账号）。**不要盲试其它隐藏命令**，以设备实际可用的厂商解锁流程为准。

解锁后 `ro.boot.flash.locked=0`、`ro.boot.verifiedbootstate=orange` 属正常。每次开机可能看到“设备已解锁”的启动警告；**不要重新锁 BL**。

## 2. 解锁后先确认设备状态 & 备份

```powershell
adb shell getprop ro.product.model          # TB371FC
adb shell getprop ro.build.display.id       # 应为 ...ZUI_16.0.474...
adb shell getconf PAGE_SIZE                 # 4096
adb shell getprop ro.boot.slot_suffix       # _b（本指南按 boot_b 写）
```

已有 Root 时，先跑只读预检并备份：

```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\check-device.ps1
powershell -ExecutionPolicy Bypass -File .\scripts\backup-boot.ps1
```

`backup-boot.ps1` 会备份 `boot_b`、`boot_a`、`dtbo_b`、`vbmeta_b` 并核对哈希，默认输出到 `backup\<时间>\`。

**如果刚解锁且设备没有任何 Root：** `su` 不可用，脚本无法在设备内 `dd` 备份；`fastboot boot` 在本机也不可用。此时请先确认型号、完整固件串、页大小、槽位与解锁状态完全匹配，再按第 3 节刷 APatch 镜像取得 Root，**开机后第一时间用 `backup-boot.ps1` 备份**。这是首次安装的已知取舍，介意的话请等待可用的免 Root 分区备份手段，不要关闭 verity 或使用来源不明的工具。

手工备份命令（需要 root）见 [安装与刷写第 3 节](install.md#3-备份必须需已有-root)。

## 3. 推荐路线：直接刷 APatch 镜像

### 3.1 刷入

推荐直接用脚本（默认 APatch 镜像，含哈希校验与回读）：

```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\check-device.ps1
powershell -ExecutionPolicy Bypass -File .\scripts\flash-boot.ps1
```

手工命令：

```powershell
# 校验镜像；应等于 16f8aa0f92aac81d27a3e39d6b65afe0f05574e6f75409bc4bdc7c7c61bd24e0
Get-FileHash .\images\boot-APatch-4.19.325.img -Algorithm SHA256

adb reboot bootloader
fastboot flash boot_b .\images\boot-APatch-4.19.325.img
fastboot reboot
```

镜像内容：适配内核 `4.19.325-perf+`（variant D：ctn730 关闭）+ 原厂 ramdisk + KernelPatch 0.14.0（初始超级密钥哈希已嵌入）。**只写 `boot_b`，`boot_a` 不动。**

刷完后镜像本身就能提供 Root。若之前装过 Magisk，其 App 已没有内核侧支持，可在 APatch 正常工作后卸载 Magisk 管理器；先不要把 `/data/adb/magisk` 数据删掉，直到确认回滚方案。

### 3.2 装 APatch 管理器并完成初始化

1. 下载并安装 **APatch 11307**（发布资产 `APatch-11307.apk`，对应 KernelPatch 0.14.0；官方发布页：<https://github.com/bmax121/APatch/releases/tag/11307>）：
   ```powershell
   adb install .\APatch-11307.apk
   ```
   若完整包中 APK 不在根目录，用 `Get-ChildItem -Recurse -Filter APatch-11307.apk` 找实际路径。
2. 打开 APatch：
   - 要求输入**超级密钥**时，输入初始值：`droidspaces123`
   - 首页「内核补丁」应显示 **工作中 · 0.14.0 (11307) · Full**
   - 「系统补丁」若显示**未安装**，点右侧安装，等它变成 **Full**（这会安装用户态 `/data/adb/ap`）
3. **立刻修改超级密钥**：APatch 设置 → 超级密钥 → 改成只有你知道的值。`droidspaces123` 是公开的临时值。

### 3.3 授权 App + 装 SELinux 规则模块

Anland 与 Droidspaces 的 `su` 需要允许，并且要用 `magisk` 上下文 + 一条 socket 规则，否则 Anland 会报 “Socket Not Found” 或反复要 root。

> [!IMPORTANT]
> `apatch-anland-setup.sh` 会**覆盖**整个 `/data/adb/ap/package_config`。如果之前已经授权过别的 App，请先备份并在脚本执行后合并回来：
> ```powershell
> adb shell "su -c 'cp /data/adb/ap/package_config /data/local/tmp/package_config.before-ds'"
> adb pull /data/local/tmp/package_config.before-ds .\package_config.before-ds
> ```

一键脚本（需已有 APatch Root）：

```powershell
adb push .\scripts\apatch-anland-setup.sh /data/local/tmp/
adb shell "su -c 'sh /data/local/tmp/apatch-anland-setup.sh'"
adb reboot
```

脚本做两件事：

1. 写 `/data/adb/ap/package_config`，为 `com.anland.consumer`（10277）和 `com.droidspaces.app`（10275）授权，`sctx=u:r:magisk:s0`；
2. 创建 `/data/adb/modules/anland-apatch-sock/`，其中 `sepolicy.rule` 放入 `allow untrusted_app magisk unix_stream_socket { read write }`。

也可以手动在 APatch 的「超级用户」页授权这两个 App（su 上下文选 **magisk**，不要用默认的 untrusted_app 上下文），再在 APatch 模块页安装同样内容的 `sepolicy.rule` 模块。重启后，Droidspaces 的模块脚本由 APatch 执行，`droidspaces daemon` 应自启。

### 3.4 想用自己的超级密钥？自行修补纯内核镜像

`images/boot-pure-4.19.325.img` 是「适配内核 + 原厂 ramdisk」的纯净 boot（无 Root 代码）。两种修补方式：

- **APatch 管理器**：安装 APatch App → 首页「安装」→「选择并修补一个文件」→ 选 `boot-pure-4.19.325.img` → 设置你自己的超级密钥 → 得到修补后的 boot 镜像 → 用 `flash-boot.ps1 -Image <修补后的文件> -ExpectSha256 <该文件的 SHA-256>` 刷入 `boot_b`。
- **命令行**（`kptools` 与 `kpimg` 在 APatch APK 里）：

  ```bash
  kptools -p -i boot-pure.img -k kpimg -S '<你的超级密钥>' -o boot-apatch.img
  ```

  产物的哈希未知，脚本需要显式传 `-ExpectSha256`；或手工 `fastboot flash boot_b` 并在刷前自行 `Get-FileHash` 留档。

> 纯镜像不含预设密钥；不要把 `droidspaces123` 当成 `boot-pure` 的初始密钥。

## 4. 备选：Magisk 路线（v1.0 legacy）

只有你明确想继续用 Magisk 时才走这条：

```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\check-device.ps1 -Image .\images\boot-nopen-variantD.img
# 在完成第 2 节备份后：
powershell -ExecutionPolicy Bypass -File .\scripts\flash-boot.ps1 -Image .\images\boot-nopen-variantD.img
```

开机后安装 Magisk 27 App（本仓库不再分发 APK，请从 Magisk 官方发布页获取并核对来源）。Anland 还需：

- 安装 Magisk 模块 `anland-magisk-sock`：`service.sh` 在开机后执行 `magiskpolicy --live "allow untrusted_app magisk unix_stream_socket { read write }"`；
- 关闭 Anland 的 Magisk 授权通知（避免 toast 刷屏）。

legacy 与 APatch 共用同一内核分支；但 Root 侧行为不同，遇到授权问题请按对应路线排查。

## 5. 刷后验证

```powershell
adb shell uname -r                      # 期望 4.19.325-perf+
adb shell "su -c 'id; getenforce'"      # uid=0(root) ...；Enforcing
adb shell "su -c 'ps -A | grep droidspaces'"
adb shell "su -c 'droidspaces check'"   # MUST HAVE 全过；仅 New mount API、IPv6 NAT 为 ✗
```

打开 Droidspaces App → 启动已有的 Debian 容器 → 点「Anland」Launch。应看到 Plasma 桌面，没有反复的 root 提示；`logcat | grep onPause` 在 10 秒内应无新增。

> 不要为了“看起来没有报错”而把 SELinux 改成 Permissive 或关闭 verity；这会把兼容性问题变成更隐蔽的稳定性/安全问题。

## 6. 回滚

- **回到原厂 / 刷前状态：** `powershell -ExecutionPolicy Bypass -File .\scripts\restore-boot.ps1`（默认用 `backup\` 下最新的 `boot_b.img`），或手工 `fastboot flash boot_b <你的 boot_b.img>`。
- **回到 legacy Magisk：** `powershell -ExecutionPolicy Bypass -File .\scripts\flash-boot.ps1 -Image .\images\boot-nopen-variantD.img`，然后启动或重新安装 Magisk 27 App；若 `/data/adb/magisk` 旧数据还在，通常无需重新初始化。
- **卸载 APatch：** 可在确认有备份后从 APatch App 首页「卸载」，但更可控的方式始终是 fastboot 刷回自己的 `boot_b.img`。
- **boot_b 无法启动：** 在 bootloader 里尝试 `fastboot --set-active=a` 切到另一槽，或重刷备份。之后**不要重新锁 BL**。

## 7. 常见问题

| 问题 | 处理 |
|---|---|
| APatch 打开后提示「未安装」/「需要超级密钥」 | 确认刷的是 `boot-APatch-4.19.325.img` 且 APatch 管理器为 11307；初始密钥先试 `droidspaces123`。 |
| Anland 弹出 `Socket Not Found` | `package_config` 里 Anland 的 `sctx` 不是 `u:r:magisk:s0`。默认的 `u:r:untrusted_app:s0` 会因 SELinux 无法访问 `/data/local/Droidspaces/Net/`，按 3.3 修正。 |
| Anland 反复要 root / 反复重连 | 缺少 `anland-apatch-sock` 模块的 socket 规则；按 3.3 安装并重启。 |
| 授权脚本会不会覆盖其它 App 的 Root 授权？ | 会。它在写入前先备份 `/data/adb/ap/package_config`，脚本跑完把旧内容合并回文件并重启。 |
| 能刷到别的机型/固件吗？ | 不能。boot 镜像包含该机型的 DTB 与固件 ramdisk，只匹配 TB371FC + ZUI 16.0.474。 |
| LSPosed 失效怎么办？ | APatch 不像 Magisk 那样内置 Zygisk，需要 ZygiskNext 或等价的 KernelPatch Zygisk 方案；未在本项目验证。 |
| 忘记改超级密钥了？ | 立刻打开 APatch 设置修改；若已暴露，按自己的威胁模型考虑重新安装/重刷。初始密钥是公开的，不应长期使用。 |

更多问题见 [FAQ](faq.md)，根因见[迁移记录](../reference/apatch-migration.md)。

# 5 分钟快速开始：TB371FC + Droidspaces（v1.1 / APatch）

> **适用设备：** Lenovo TB371FC（小新 Pad Pro 12.7 2023，SM8250）+ ZUI 16.0.474  
> **完整版本串：** `TB371FC_CN_OPEN_USER_Q00028.1_U_ZUI_16.0.474_ST_241129`  
> **目标版本：** v1.1，推荐 `boot-APatch-4.19.325.img`  
> **耗时：** 刷写约 5 分钟，不含下载和首次开机；第一次操作请预留 20 分钟读完警告并验证。

[← 返回 README](../../README.md) · [完整安装指南](install.md) · [APatch Root 全流程](root-apatch.md) · [FAQ](faq.md)

## 开始前检查

- 平板是 **TB371FC**，系统版本 **ZUI 16.0.474**，内核页大小 4096，当前槽位 `_b`。
- bootloader **已解锁**；Windows 已装好 `adb` 与 `fastboot`，`adb devices` 显示 `device`。
- 已下载 [`tb371fc-droidspaces-v1.1.zip`](https://github.com/usre13243296/tb371fc-droidspaces/releases/download/v1.1/tb371fc-droidspaces-v1.1.zip) 并解压。下面命令都从**解压后的根目录**运行。
- 已有可用 Root（例如原 Magisk）时，可以先做备份再刷；**如果刚解锁且没有任何 Root，`su` 备份尚不可用，请先看 [Root 指南第 1–3 节](root-apatch.md)**，确认固件完全一致后再继续。
- 解锁 BL 会清空全部数据。先备份照片、微信等个人资料。

> [!WARNING]
> `fastboot boot` 在本机 bootloader 上不可用，不能临时启动试错；备份是主要退路。任何预检失败、哈希不符或备份失败，都**不要刷**。只刷 `boot_b`，不要动其它分区，也不要重新锁 BL。

## 第 1 步：只读预检（不写入设备）

```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\check-device.ps1
```

脚本会核对：ADB 设备、型号、固件、槽位、解锁状态、4096 页大小、`boot_b` 大小，以及 `images\boot-APatch-4.19.325.img` 的 SHA-256。

**通过标准：** 末尾出现 `预检通过`。若出现 `[FAIL]`，按提示处理后重跑；没有 root 时脚本可能给出备份/回读相关 `[WARN]`，但型号、固件、页大小和解锁状态必须通过。

手工核对镜像哈希：

```powershell
Get-FileHash .\images\boot-APatch-4.19.325.img -Algorithm SHA256
# 应为 16F8AA0F92AAC81D27A3E39D6B65AFE0F05574E6F75409BC4BDC7C7C61BD24E0
```

## 第 2 步：备份（刷机前必须成功）

```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\backup-boot.ps1
```

脚本需要 root，会备份 `boot_b`、`boot_a`、`dtbo_b`、`vbmeta_b` 到 `backup\<时间>\`，并自动比较设备端与电脑端 SHA-256。

**通过标准：** 四项均为 `[ OK ]`，并显示 `备份完成并已校验`。保留整个 `backup\` 目录。

## 第 3 步：刷入推荐的 APatch 镜像

```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\flash-boot.ps1
```

脚本默认使用 `images\boot-APatch-4.19.325.img` 与它的 SHA-256；只写 `boot_b`，自动重启、等待开机，再从设备回读 `boot_b` 校验。

**通过标准：** 约 45 秒后显示 `回读校验通过`。首次启动可能较慢。若回读不一致或设备无法开机，立刻执行第 6 步回滚。

## 第 4 步：安装 APatch 并初始化（在平板上）

1. 安装 APatch 11307（发布页的 `APatch-11307.apk`；完整包中可先运行 `Get-ChildItem -Recurse -Filter APatch-11307.apk` 确认路径）：

   ```powershell
   adb install .\APatch-11307.apk
   ```

2. 打开 APatch，输入初始**超级密钥**：`droidspaces123`。
3. 确认「内核补丁」显示 **工作中 · 0.14.0 (11307) · Full**。若「系统补丁」显示未安装，点右侧安装，等它变为 **Full**。
4. **立刻修改超级密钥**：APatch 设置 → 超级密钥 → 换成只有你知道的值。`droidspaces123` 是公开的临时值。

## 第 5 步：授权 Anland / Droidspaces 并重启

```powershell
adb push .\scripts\apatch-anland-setup.sh /data/local/tmp/
adb shell "su -c 'sh /data/local/tmp/apatch-anland-setup.sh'"
adb reboot
```

脚本会写入两条授权：`com.anland.consumer` 与 `com.droidspaces.app`，`sctx=u:r:magisk:s0`，并创建 `anland-apatch-sock` SELinux 规则模块。它用**整份** `/data/adb/ap/package_config` 覆盖写入；如果之前有其它 App 的授权，请先阅读 [Root 指南 3.3 节](root-apatch.md#33-授权-app--装-selinux-规则模块) 再决定是否先备份该文件。

重启后，Droidspaces 模块脚本由 APatch 执行，daemon 应能自启。

## 第 6 步：验证（全部为只读）

```powershell
adb shell uname -r
# 期望：4.19.325-perf+

adb shell "su -c 'id; getenforce'"
# 期望：uid=0(root) ...；Enforcing

adb shell "su -c 'droidspaces check'"
# 期望：[MUST HAVE] 全过；New mount API、IPv6 NAT 为 ✗ 属已知限制

adb shell "su -c 'ps -A | grep droidspaces'"
# 期望：能看到 droidspaces daemon
```

然后在 Droidspaces App 中启动一个容器（例如已有的 Debian），从 Anland 启动桌面，确认 Plasma 正常显示、没有反复弹 Root 授权。

逐项验证命令与日志判读见 [完整安装指南第 5 节](install.md#5-刷后验证)。

## 出问题：立即回滚

```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\restore-boot.ps1
```

它默认刷回 `backup\` 下最新的 `boot_b.img`。也可以显式指定：

```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\restore-boot.ps1 -Image .\backup\20261216-120000\boot_b.img
```

更严重时，在 bootloader 中尝试切到 `boot_a`：`fastboot --set-active=a`。**不要重新锁 BL。**

## 接下来

- 首次安装后的细节、手工 commands（Linux/macOS）与 legacy Magisk 路线：[安装与刷写](install.md)
- Chrome 视频绿屏/紫条：[视频修复](../troubleshooting/video-green-screen.md)
- Dolphin / Ark 右键卡死 1–2 分钟：[桌面修复](../troubleshooting/ark-context-menu-hang.md)
- 其它问题：[FAQ](faq.md) · [兼容性与已知限制](../reference/compatibility.md)

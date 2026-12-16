# TB371FC Droidspaces 常见问题（FAQ）

[← 返回 README](../../README.md) · [快速开始](quick-start.md) · [完整安装指南](install.md) · [兼容性矩阵](../reference/compatibility.md)

## 下载与选型

### 我该下载哪个文件？

新手下载 [**`tb371fc-droidspaces-v1.1.zip`**](https://github.com/usre13243296/tb371fc-droidspaces/releases/download/v1.1/tb371fc-droidspaces-v1.1.zip) 完整包，解压后从根目录运行脚本。它包含镜像、脚本、文档与 APatch 管理器。只想要 boot 镜像就下 `boot-APatch-4.19.325.img`，但还需要单独安装 APatch 管理器。

完整包解压后应包含 `images/`、`scripts/`、`docs/`。仓库的 Git 树里没有 96 MiB 的镜像；二进制在 [Releases](https://github.com/usre13243296/tb371fc-droidspaces/releases/tag/v1.1) 里。若只下载单文件，请放到 `images\` 下，或用脚本的 `-Image` 参数指向它。

### APatch 镜像、纯镜像、legacy Magisk 镜像有什么区别？

| 镜像 | 适用情况 |
|---|---|
| `boot-APatch-4.19.325.img` | **推荐**。适配内核 + 原厂 ramdisk + KernelPatch 0.14.0；初始超级密钥 `droidspaces123`。 |
| `boot-pure-4.19.325.img` | 想用自己的超级密钥、自行用 APatch 管理器修补；无预设 Root。 |
| `boot-nopen-variantD.img` | v1.0 legacy，使用 Magisk 27 ramdisk；只有明确要继续用 Magisk 才选。 |

### 初始超级密钥是什么？为什么必须修改？

推荐 APatch 镜像的初始值是 `droidspaces123`。它是公开的临时值，任何知道它的人都能尝试获取 Root；刷完并在 APatch 里完成初始化后，请**立刻**在设置中改成自己的强密钥。想避免使用预设值，可改用 `boot-pure` 自行修补。

### 下载后需要校验吗？

需要。`check-device.ps1` 与 `flash-boot.ps1` 会按已知文件名自动校验 SHA-256。核心值：

```text
boot-APatch-4.19.325.img
16f8aa0f92aac81d27a3e39d6b65afe0f05574e6f75409bc4bdc7c7c61bd24e0

boot-pure-4.19.325.img
33e9684d18cd16e082bdea9ff01a921cd6d49bd0cbf18f5080f965788da67486

tb371fc-droidspaces-v1.1.zip
7a25f20f20d8f945e9360844bd81e82a82d6c9864ecd9241067e9e856d0be3b5

APatch-11307.apk
ebe74d0c404d438bae4a3195708463ec70e9e4e54450b51a991cc9e735e57be5

boot-nopen-variantD.img (legacy)
db159369cfc0e44a7f3cb635fc92b88c08191bb0f0510675a774c83361761bf9
```

哈希不符就不要刷。发布页还附有 `SHA256SUMS.txt`。

## 兼容性与前提

### 哪些设备与固件能刷？

**只有 Lenovo TB371FC（小新 Pad Pro 12.7 2023，SM8250 / 骁龙 870）+ ZUI 16.0.474**，完整版本串为 `TB371FC_CN_OPEN_USER_Q00028.1_U_ZUI_16.0.474_ST_241129`，Android 14，内核页大小 4096，已解锁 bootloader，目标槽位 `boot_b`。

其它联想型号、TB371FC 的其它固件版本、非 4K 页、GKI 设备均不支持。具体验证状态见[兼容性矩阵](../reference/compatibility.md)。

### 必须解锁 bootloader 吗？

是。未解锁不能刷入 `boot_b`，本项目的 APatch 镜像也不会绕过这一前提。解锁会清空全部用户数据；**不要**为了消除启动警告而重新锁 BL。

### 刷机会清空数据吗？

正常流程只写 `boot_b`，不会主动清数据。**解锁 bootloader 会清空数据**；这是两件不同的事。操作前仍应先备份重要数据，尤其是准备从原厂首次解锁时。

### 一定要先装 Magisk 或 KernelSU 吗？

不用。解锁后直接刷 `boot-APatch-4.19.325.img`，再安装 APatch 11307、输入 `droidspaces123`、安装系统补丁、修改超级密钥并运行授权脚本即可。KernelSU 在本机实测 `ksud` 用户态自举失败，项目也不再推荐。

### 系统 OTA 更新后还能直接用吗？

不要默认可以。OTA 可能替换 `boot_b`，或把固件升级到本项目未支持的版本。更新后先重新核对 `ro.build.display.id` 与 `uname -r`；若固件不再是 ZUI 16.0.474，请停止刷写旧镜像，等待对应版本适配。刷前重新跑 `check-device.ps1`。

### 哪些功能已经真机验证，哪些有取舍？

已验证内核启动、Root/SELinux、显示与触控、Wi-Fi/蓝牙/传感器、音频、相机服务、充电、息屏、手写笔书写、`droidspaces check` MUST HAVE、Alpine 容器、资源限制与重启，以及 Debian + Plasma / Anland 路线。

已知取舍：手写笔**无线充电/配对/电量显示**不可用；`SYSVIPC`、`IP6_NF_NAT`、New mount API 不可用；APatch 下 LSPosed 失效。详见[兼容性矩阵](../reference/compatibility.md)。

## 安装与 Root

### 预检失败、备份失败或哈希不符怎么办？

**停止，不要刷。** 预检失败先按输出确认型号、固件、页大小、解锁状态与 boot_b 大小；哈希不符重新下载；备份失败先确认 `su` 可用、USB 稳定和磁盘空间足够。不要修改脚本绕过检查，也不要关闭 SELinux/verity 来“让检查通过”。

### 刚解锁还没有 Root，怎么备份？

`backup-boot.ps1` 依赖设备上的 `su`，刚解锁且没有 Root 时无法执行；本机 `fastboot boot` 也不可用。请先确认完整固件串、页大小与解锁状态与要求完全一致，再直接刷 `boot-APatch-4.19.325.img` 获得 Root，开机后第一时间备份。这是首次安装的已知风险，详见 [Root 指南第 2 节](root-apatch.md#2-解锁后先确认设备状态--备份)。

### APatch 初始化时要注意什么？

安装 APatch 11307 → 输入 `droidspaces123` → 确认「内核补丁」显示工作中（0.14.0 / 11307 / Full）→ 若「系统补丁」未安装，点安装直到 Full → **立刻修改超级密钥** → 运行 `scripts/apatch-anland-setup.sh` → 重启。没有“系统补丁”为 Full 时，Root 授权与模块执行可能不完整。

### Anland 报 `Socket Not Found` 或反复要 Root 怎么办？

先确认授权脚本已运行并重启。脚本会把 `com.anland.consumer` 和 `com.droidspaces.app` 的 `sctx` 设为 `u:r:magisk:s0`，并安装 `anland-apatch-sock` 模块的 socket 规则。它是 Anland 在 APatch 下访问 `/data/local/Droidspaces/Net/` 所必需的。手工改授权时，不要用默认的 `u:r:untrusted_app:s0`。

注意脚本会覆盖整个 `/data/adb/ap/package_config`；已经有其它授权时，先按 [Root 指南 3.3 节](root-apatch.md#33-授权-app--装-selinux-规则模块) 备份并合并。

### 为什么日志里有 `module_layout`、`Unknown control` 之类的“错误”？

`disagrees about version of symbol module_layout` 是驱动全内建、`/vendor/lib/modules` 旧签名模块不再加载的预期现象。视频排障中的 `Unknown control 0x992016`、`MESA: kgsl_pipe_get_param`、`REQBUFS` 回退警告也多为已知噪声，不是绿屏根因。判断标准是实际功能是否正常，而不是 grep 到 error 就断定致命。

## 容器、桌面与修复

### 容器启动后 `ping` 不通？

容器发行版通常要自己启动 DHCP 客户端，例如 Alpine：

```bash
ip -4 addr
udhcpc -i eth0
ping -c 2 223.5.5.5
```

Droidspaces 负责宿主侧 NAT；先确认容器拿到了 `172.28.x.x` 之类的地址，再检查 DNS/路由。`droidspaces check` 中 `IPv6 NAT` 为 ✗ 是已知限制，基础 IPv4 NAT 容器已实测可用。

### 可以跑 systemd、Docker 或 Podman 吗？

基础 Alpine 与 Debian + Plasma 路线已验证；systemd 258+（依赖 New mount API 的降级路径）与 Docker/Podman 嵌套容器**未验证**。4.19 内核没有 New mount API，`droidspaces check` 对应项会是 ✗，但不阻塞已测的基础容器。不要把它们说成已支持。

### Chrome 播放视频绿屏、紫条或花屏怎么办？

这是 **DroidSpaces Media Decode 0.5.1 的 VA 驱动**把 Kona 4.19 的 512 对齐 NV12 几何错误改为 128/32 对齐导致的，不是 Anland 或本次内核配置的问题。用容器内脚本修复（先 status，再 apply，再重启 Chrome/GPU 进程并自测）：

```bash
bash scripts/tb371fc-fix-vaapi-stride.sh status
bash scripts/tb371fc-fix-vaapi-stride.sh apply
bash scripts/video-vaapi-selftest.sh
```

根因、证据、依赖与回滚见[视频绿屏事故记录](../troubleshooting/video-green-screen.md)。脚本只对已知 0.5.1 版本生效，别的版本会拒绝而不是盲改。

### Dolphin 右键菜单卡 1–2 分钟怎么办？

这是 Ark 的 `libarchiveHasLzo()` 在本机 Qt/QProcess 环境下等 `ldd` 超时，不是内核输入驱动问题。在容器内以 root 运行：

```bash
python3 scripts/tb371fc-fix-ark-lzo.py status
python3 scripts/tb371fc-fix-ark-lzo.py apply
pkill -x dolphin
```

脚本会核对 `libkerfuffle.so.25.04.3` 的已知 SHA-256、备份并支持 `revert`；Ark 升级后旧脚本会拒绝，需重新定位。参见[桌面右键事故记录](../troubleshooting/ark-context-menu-hang.md)与[调试方法论](../methodology/debug-desktop.md)。

### 手写笔还能写字吗？能恢复无线充电吗？

能写字，输入来自 NVT 触控笔通路。为规避 ctn730 反复重连导致无法息屏，内核关闭了 NXP 无线充电/配对/电量控制器。需要配对新笔或看电量时，可临时刷回原厂 boot 或自己的原始 `boot_b` 备份，完成后再刷回本内核。

### 视频绿屏修复后需要重刷内核吗？

不需要。视频修复在 Debian 容器里改的是 VA 驱动 `msm_drm_drv_video.so`；`revert` 也只恢复该库。若修改后 Chrome 仍异常，先完全重启 Chrome（至少重启它的 GPU 进程）让新库生效，再跑 `video-vaapi-selftest.sh`。

## 回滚与安全

### 怎么回到原厂或回退到之前的内核？

在完整包根目录运行：

```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\restore-boot.ps1
```

它会使用 `backup\` 下最新的 `boot_b.img`；也可以用 `-Image` 指定某个备份。`boot_b` 无法启动时，在 bootloader 尝试 `fastboot --set-active=a` 或重刷备份。**不要重新锁 BL。**

### 能回退到 Magisk 吗？

可以。刷入 `images\boot-nopen-variantD.img`（v1.0 legacy），再启动或重新安装 Magisk 27 App；若 `/data/adb/magisk` 旧数据仍在，通常无需重新初始化。Anland 在 Magisk 下需要单独的 socket 规则模块。细节见 [Root 指南第 4 节](root-apatch.md#4-备选magisk-路线v10-legacy)。

### 出现异常日志，第一件事是关 SELinux 吗？

不是。先把 SELinux 改为 Permissive、关闭 verity 或模块签名，只会把兼容性问题变成更隐蔽的安全与稳定性风险。先保留日志，按[兼容性矩阵](../reference/compatibility.md)、[桌面调试方法论](../methodology/debug-desktop.md)和[视频方法论](../methodology/video-vaapi.md)分层定位，再决定回滚或修复。

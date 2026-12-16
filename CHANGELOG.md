# Changelog

## 2026-12-16 — 文档导航、上手体验与 SEO/GEO 重构

- README 改为“先判断适用性 → 选下载 → 最短路径 → 验证结果 → 文档地图”的行动优先结构；
  新增 [英文概览](README.en.md)、[5 分钟快速开始](docs/getting-started/quick-start.md)、
  [FAQ](docs/getting-started/faq.md)、[文档索引](docs/README.md)。
- 长文档迁入 `docs/getting-started/`、`docs/reference/`、`docs/troubleshooting/`、
  `docs/methodology/` 与 `docs/archive/`；修复原先失效的 `../scripts/` 链接。
- 新增 GitHub Pages 文档站（`site/`）：中文首页、安装、Root、兼容性、故障排查与英文概览；
  加入 canonical、hreflang、Open Graph、JSON-LD（HowTo / FAQ / TechArticle）、`robots.txt`、
  `sitemap.xml`、[`llms.txt`](https://usre13243296.github.io/tb371fc-droidspaces/llms.txt) 与
  `llms-full.txt`。
- `scripts/flash-boot.ps1`、`scripts/check-device.ps1` 的默认镜像改为推荐的
  `boot-APatch-4.19.325.img`，按文件名自动匹配三个已知镜像的 SHA-256，避免误刷旧 Magisk 镜像。
- `scripts/apatch-grant.sh` 的 `sctx` 修正为 `u:r:magisk:s0`；`verify-device.sh` 不再把
  Magisk 当作唯一 Root 方案。
- 新增 `CONTRIBUTING.md`、`SECURITY.md` 与 Issue 表单；修正兼容性文档中 v1.1 的 Root 信息。

## 2026-12-16 — 视频修复：Chrome/VA-API 绿屏花屏（NV12 几何）

- 定位：DroidSpaces Media Decode 0.5.1+d6b16e56 的 VA 驱动假设 stride 按 128、slice_height 按 32 对齐，
  把本机 64 位 Kona 4.19 内核 `msm_media_info.h` 的 512 对齐 NV12 几何改错
  （720p：`1536/1024` → `1280/736`；1080p：`2048/1536` → `1920/1088`）。
  证据：`sizeimage=2359296` 正好是 `1536×1024×3/2`；修复前 FFmpeg 软/硬解 MD5 不等，硬解首帧绿紫条。
- 修复：把 `vaapi-driver/src/v4l2_backend.c` 的 stride/slice 对齐改为 512（仅 8bit NV12），重新编
  `msm_drm_drv_video.so`；不改内核、不改 Anland。修复后多分辨率/码流软硬解 MD5 全等（含 1080p、4K、HEVC、VP9）。
- 新增[视频绿屏事故记录](docs/troubleshooting/video-green-screen.md)、
  [视频 VA-API 方法论](docs/methodology/video-vaapi.md)、
  `patches/vaapi-kona-512-stride-slice.patch`、`scripts/video-vaapi-selftest.sh`、
  `scripts/tb371fc-fix-vaapi-stride.sh`。

## 2026-12-15 — 桌面修复：Dolphin / Ark 右键卡死

- 定位：Dolphin 右键加载 Ark 的 compress/extract KFileItemAction 插件，触发
  `Kerfuffle::PluginManager::libarchiveHasLzo()` 同步执行 `ldd`；Qt 6.8.2 的 QProcess
  等不到子进程退出通知（`ldd` 变僵尸），右键被阻塞 1–2 分钟。实测与内核无关。
- 修复：`libarchiveHasLzo()` 改为直接返回 false（本机 libarchive 未链接 liblzo），恢复
  Ark 的压缩/解压右键菜单；脚本 `scripts/tb371fc-fix-ark-lzo.py`（SHA 校验/备份/revert）。
- 新增[桌面右键卡死事故记录](docs/troubleshooting/ark-context-menu-hang.md)、
  [桌面调试方法论](docs/methodology/debug-desktop.md)、`scripts/uinput_mouse.c`。

## v1.1 — 2026-12-15

Root 迁移到 **APatch（KernelPatch 0.14.0）**。

### 新增

- `images/boot-APatch-4.19.325.img`：我们自己的 4.19.325-perf+ 内核（variant D）+ 原厂 ramdisk +
  KernelPatch 0.14.0。超级密钥（临时）`droidspaces123`。
- `images/boot-pure-4.19.325.img`：纯净 boot（同内核、原厂 ramdisk，无 root），供自行 APatch 修补。
- [Root 指南](docs/getting-started/root-apatch.md)：解锁 BL → APatch root → 刷本包的完整指南。
- [APatch 迁移记录](docs/reference/apatch-migration.md)：Magisk → KernelSU（失败）→ APatch。
- `scripts/apatch-grant.sh`、`scripts/apatch-anland-setup.sh`：APatch 授权与 SELinux 规则模块脚本。
- `dl/apatch/APatch-11307.apk`：APatch 管理器（官方文件）。

### 变更

- 推荐 Root 方案由 Magisk 改为 APatch（社区内核树 v2.3 已放弃 KernelSU）。
- 说明：解锁 BL 后**直接刷 APatch 镜像**即可，无需先装 Magisk/KernelSU。

### 保留

- v1.0 的 `boot-nopen-variantD.img`（Magisk 27 ramdisk）仍保留，legacy。
- [手写笔事故记录](docs/troubleshooting/pen-suspend.md)、[BUILD](docs/reference/build.md)、
  [INSTALL](docs/getting-started/install.md)、[COMPATIBILITY](docs/reference/compatibility.md)、
  [NOTICE](docs/reference/notice.md)。

## v1.0 — 2026-12-13

首个公开版本，基于 `smith-dog/kernel-tb371fc` @ `c3df39c5`（4.19.325-perf+）。

- 配置：`NF_TABLES`、`NETFILTER_XT_TARGET_MASQUERADE`、`CGROUP_NET_PRIO`；关闭 `NFC_NXP_CTN730`
  （规避手写笔反复重连/无法息屏）；不开 SYSVIPC/IP6_NF_NAT（AOSP 兼容矩阵冲突）。
- 新增 `drivers/misc/ctn730_stub.c` 与 Makefile 条件编译。

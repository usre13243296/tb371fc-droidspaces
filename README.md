![TB371FC Droidspaces Kernel：小新 Pad Pro 12.7 2023 的 4.19.325 内核、APatch Root 与 Linux 容器支持](site/assets/og-cover.png)

# TB371FC Droidspaces Kernel

**给联想小新 Pad Pro 12.7 2023（TB371FC / SM8250 / kona）用的 4.19.325 内核：通过 [Droidspaces](https://www.droidspaces.org/) 运行完整的 Linux 容器，并预置 APatch Root。**

[![Latest release](https://img.shields.io/github/v/release/usre13243296/tb371fc-droidspaces?display_name=tag&label=release)](https://github.com/usre13243296/tb371fc-droidspaces/releases/latest)
[![Docs site](https://img.shields.io/badge/docs-online-2ea44f)](https://usre13243296.github.io/tb371fc-droidspaces/)
[![License: GPL-2.0](https://img.shields.io/badge/license-GPL--2.0-blue)](docs/reference/notice.md)

[快速开始](docs/getting-started/quick-start.md) · [安装与刷写](docs/getting-started/install.md) · [APatch Root](docs/getting-started/root-apatch.md) · [兼容性](docs/reference/compatibility.md) · [常见问题](docs/getting-started/faq.md) · [English overview](README.en.md)

> [!WARNING]
> **仅支持 Lenovo TB371FC + ZUI 16.0.474（`TB371FC_CN_OPEN_USER_Q00028.1_U_ZUI_16.0.474_ST_241129`）+ 4K 页 + 已解锁 bootloader。**
> 其它机型或固件不要刷。刷写只写 `boot_b`；刷前必须预检并备份。本项目是社区非官方作品，刷机风险自负。

## 30 秒判断：这个项目适合你吗？

| 项目 | 要求 / 状态 |
|---|---|
| 设备 | Lenovo TB371FC（小新 Pad Pro 12.7 2023，骁龙 870 / SM8250 / kona） |
| 系统 | Android 14 / ZUI 16.0.474，内核页大小 4096，当前槽位 `_b` |
| Root | **推荐 APatch 11307 + KernelPatch 0.14.0**；v1.0 的 Magisk 27 镜像保留为 legacy |
| 内核 | `4.19.325-perf+`，非 GKI，驱动全内建；基线 `smith-dog/kernel-tb371fc@c3df39c5` |
| 已实测 | 正常开机与息屏、Wi-Fi/蓝牙/音频/相机服务、触控与手写笔书写、Alpine 与 Debian 容器、Anland 桌面 |
| 主要取舍 | 手写笔无线充电/配对/电量显示不可用；SysV IPC、IPv6 NAT、New mount API、LSPosed 不可用 |

不是 TB371FC，或者固件不是 ZUI 16.0.474？**请停止，不要刷。** 先看[兼容性与验证矩阵](docs/reference/compatibility.md)。

## 从这里开始

| 你的情况 | 先看这里 |
|---|---|
| 第一次安装，想按最短路径完成 | **[5 分钟快速开始](docs/getting-started/quick-start.md)** |
| 要完整步骤、每步验证与手工命令 | [安装与刷写](docs/getting-started/install.md) |
| 要从解锁 BL 开始，或处理 APatch 授权 | [APatch Root 全流程](docs/getting-started/root-apatch.md) |
| 刷完出现异常 / 想回滚 | [故障排查](docs/getting-started/faq.md) · [视频绿屏](docs/troubleshooting/video-green-screen.md) · [Dolphin 右键卡死](docs/troubleshooting/ark-context-menu-hang.md) |
| 要自己编译、换内核或打包 | [从零复现构建](docs/reference/build.md) |
| 想了解为什么这样选 | [Root 迁移记录](docs/reference/apatch-migration.md) · [问题与方法论](docs/README.md#方法论与事故记录) |

## 下载 v1.1（推荐）

**下载入口：<https://github.com/usre13243296/tb371fc-droidspaces/releases/tag/v1.1>**

| 文件 | 用途 | SHA-256 |
|---|---|---|
| [`tb371fc-droidspaces-v1.1.zip`](https://github.com/usre13243296/tb371fc-droidspaces/releases/download/v1.1/tb371fc-droidspaces-v1.1.zip) | **推荐给新手**：完整包（镜像、脚本、文档、APatch 管理器）。解压后再操作。 | `7a25f20f20d8f945e9360844bd81e82a82d6c9864ecd9241067e9e856d0be3b5` |
| [`boot-APatch-4.19.325.img`](https://github.com/usre13243296/tb371fc-droidspaces/releases/download/v1.1/boot-APatch-4.19.325.img) | **推荐镜像**：适配内核 + 原厂 ramdisk + KernelPatch 0.14.0（初始超级密钥 `droidspaces123`）。 | `16f8aa0f92aac81d27a3e39d6b65afe0f05574e6f75409bc4bdc7c7c61bd24e0` |
| [`boot-pure-4.19.325.img`](https://github.com/usre13243296/tb371fc-droidspaces/releases/download/v1.1/boot-pure-4.19.325.img) | 纯净 boot：同内核、原厂 ramdisk、无 Root；用 APatch 管理器自行修补。 | `33e9684d18cd16e082bdea9ff01a921cd6d49bd0cbf18f5080f965788da67486` |
| [`APatch-11307.apk`](https://github.com/usre13243296/tb371fc-droidspaces/releases/download/v1.1/APatch-11307.apk) | 官方 APatch 11307 管理器。 | `ebe74d0c404d438bae4a3195708463ec70e9e4e54450b51a991cc9e735e57be5` |
| [`SHA256SUMS.txt`](https://github.com/usre13243296/tb371fc-droidspaces/releases/download/v1.1/SHA256SUMS.txt) | 官方发布校验和清单。 | — |

<details>
<summary>旧版 v1.0（Magisk 27 legacy）与裸内核</summary>

| 文件 | 用途 | SHA-256 |
|---|---|---|
| [`boot-nopen-variantD.img`](https://github.com/usre13243296/tb371fc-droidspaces/releases/download/v1.0/boot-nopen-variantD.img) | v1.0 旧版：适配内核 + Magisk 27 ramdisk。仅在明确要继续用 Magisk 时选。 | `db159369cfc0e44a7f3cb635fc92b88c08191bb0f0510675a774c83361761bf9` |
| [`Image-4.19.325-perf+.img`](https://github.com/usre13243296/tb371fc-droidspaces/releases/download/v1.0/Image-4.19.325-perf%2B.img) | 裸内核，供自行打包。 | `3d717a5f2745a3b75774b4178d9990746c957a64d9449ddf7eebeb0f02343e26` |

旧版 v1.0 发布页保留不变：<https://github.com/usre13243296/tb371fc-droidspaces/releases/tag/v1.0>。

</details>

> 仓库源码不直接存放 96 MiB 的 boot 镜像；镜像与完整 ZIP 都在 **Releases**。  
> 完整包解压后目录中应有 `images/`、`scripts/` 和 `docs/`。以下命令都从**解压后的根目录**运行。

## 最短上手路径（Windows，已有 Root 时）

```powershell
# 0) 先下载并解压 tb371fc-droidspaces-v1.1.zip，再进入解压目录
# 1) 只读预检：型号、固件、页大小、分区、BL、镜像 SHA-256
powershell -ExecutionPolicy Bypass -File .\scripts\check-device.ps1

# 2) 备份 boot_b / boot_a / dtbo_b / vbmeta_b，并自动核对哈希（需要 root）
powershell -ExecutionPolicy Bypass -File .\scripts\backup-boot.ps1

# 3) 刷入推荐的 APatch 镜像到 boot_b，重启并回读校验
powershell -ExecutionPolicy Bypass -File .\scripts\flash-boot.ps1

# 4) 开机后安装 APatch 11307 → 输入初始密钥 droidspaces123 → 点「安装系统补丁」
#    然后立刻在 APatch 设置里改成你自己的超级密钥
adb install .\APatch-11307.apk

# 5) 授权 Anland / Droidspaces 并安装 socket SELinux 规则模块，然后重启
adb push .\scripts\apatch-anland-setup.sh /data/local/tmp/
adb shell "su -c 'sh /data/local/tmp/apatch-anland-setup.sh'"
adb reboot
```

- `check-device.ps1` 任一项 `[FAIL]` 都不要继续；`backup-boot.ps1` 成功后才能刷。
- 第 4 步的 APK 也可从[发布页](https://github.com/usre13243296/tb371fc-droidspaces/releases/tag/v1.1)单独下载；在完整包中请用 `Get-ChildItem -Recurse -Filter APatch-11307.apk` 找实际路径。
- **解锁 BL 会清空数据。** 若设备解锁后还没有任何 Root，无法用 `su` 备份；请先读 [APatch Root 指南](docs/getting-started/root-apatch.md) 的解锁与首次安装说明，并确认固件版本完全一致。
- 回滚：`powershell -ExecutionPolicy Bypass -File .\scripts\restore-boot.ps1`（默认使用 `backup\` 下最新的 `boot_b.img`），或看[回滚章节](docs/getting-started/install.md#7-回滚)。

## v1.1 与 2026-12-16 的更新

- **Root 改为 APatch**：社区内核树 v2.3 已放弃 KernelSU；本机实测 `ksud` 用户态无法自举，而 APatch 11307 + KernelPatch 0.14.0 一次成功。
- **解锁后无需先装 Magisk/KernelSU**：推荐镜像已经把内核和 KernelPatch 一起打包；`boot-pure` 留给想自己设置密钥的人。
- **Dolphin / Ark 右键卡死修复**：根因是 Ark 的 `libarchiveHasLzo()` 同步等 `ldd`；脚本可直接修补、校验并支持回滚。
- **Chrome / VA-API 视频绿屏修复**：根因是 DroidSpaces Media Decode 0.5.1 对 Kona 4.19 的 NV12 几何假设错误；补丁及 9 组软/硬解对照测试已验证。**此修复在容器里，不在内核里。**

完整记录见 [CHANGELOG](CHANGELOG.md)。

## 验证结果与已知限制

| 已验证 | 说明 |
|---|---|
| 内核与稳定性 | `4.19.325-perf+` 多次重启正常；无 AOSP 兼容矩阵弹窗；可正常息屏/唤醒 |
| Root 与桌面 | APatch Full 工作正常；`su -c id` 为 `u:r:magisk:s0` 且 SELinux Enforcing；Anland 桌面稳定 |
| 容器 | Alpine 3.25 与 Debian + Plasma 路径已验证；`droidspaces check` 的 MUST HAVE 全过；内存/CPU/PID 限制和重启正常 |
| 日常硬件 | 显示 120 Hz、触控、Wi-Fi、蓝牙、传感器、音频、相机服务、充电 |
| 容器内修复 | Dolphin/Ark 右键修复；Chrome/VA-API 的 720p–4K、H.264/HEVC/VP9 软硬解 MD5 一致 |

| 已知限制 | 影响 |
|---|---|
| `ctn730` 手写笔无线充电驱动关闭 | **书写正常**；无线充电、配对新笔、电量显示不可用（为规避无法息屏） |
| `SYSVIPC`、`IP6_NF_NAT` 刻意未开 | SysV IPC 与 IPv6 NAT 不可用（开启会触发每次开机的 AOSP 兼容矩阵弹窗） |
| 4.19 没有 New mount API | `droidspaces check` 该项为 ✗，不阻塞已测的基础容器 |
| APatch 没有 Zygisk | LSPosed 失效；需 ZygiskNext 或等价方案 |
| 初始超级密钥是公开值 | 刷完立即在 APatch 设置中修改 |
| 未验证项 | 相机实拍、USB-OTG、深度睡眠唤醒、长时间音频、Docker/Podman、systemd 258+、VP8 硬解 |

详细证据与适用边界见[兼容性矩阵](docs/reference/compatibility.md)。

## 常见问题

### 解锁 BL 后必须先装 Magisk 或 KernelSU 吗？

不需要。直接刷 `boot-APatch-4.19.325.img`，再安装 APatch 11307、输入初始密钥 `droidspaces123`、安装系统补丁并修改密钥。然后运行 `scripts/apatch-anland-setup.sh` 授权。完整步骤见 [APatch Root 指南](docs/getting-started/root-apatch.md)。

### 下载哪个文件，能直接刷吗？

新手下载 `tb371fc-droidspaces-v1.1.zip` 并解压，用完整包中的脚本操作。只下载单个文件时，请选 `boot-APatch-4.19.325.img`；它应放进 `images/` 目录（或给脚本传 `-Image` 参数）。刷前核对 SHA-256。

### 只支持这一个固件吗？

是。只支持 TB371FC + `ZUI_16.0.474`（完整版本串见页首）+ 4K 页。其它固件即使型号相同也可能因 DTB/ramdisk 不匹配而无法开机。换固件后请等待对应版本并重新验证。

### 刷完蓝牙、Wi-Fi 等模块日志有 `module_layout` 警告，正常吗？

正常。本内核把驱动全部内建，`/vendor/lib/modules` 的旧签名模块不再加载，日志出现 `disagrees about version of symbol module_layout` 属预期；只要对应硬件可用即可。若实际功能不可用，请按[故障排查](docs/getting-started/faq.md)收集日志，不要关闭 SELinux 或 verity 来掩盖问题。

### 手写笔还能写字吗？为什么没有电量？

能写字。关闭的是 `ctn730`（NXP 无线充电/配对/电量控制器），保留的是 NVT 触控笔通路。要配对新笔或看电量，可临时刷回出厂 boot 或原始 `boot_b` 备份，完成后再刷回本内核。原因见[手写笔反复重连事故记录](docs/troubleshooting/pen-suspend.md)。

### 怎么回到原厂？

用 `scripts/restore-boot.ps1` 刷回你自己备份的 `boot_b.img`。如果 `boot_b` 完全无法启动，可在 bootloader 中尝试 `fastboot --set-active=a` 切到其它槽，或重刷备份。**不要重新锁 BL。** 详见[回滚步骤](docs/getting-started/install.md#7-回滚)。

### Chrome 视频绿屏 / 紫条，或 Dolphin 右键卡 1–2 分钟怎么办？

两者都已定位并提供了带备份和回滚的脚本：视频绿屏看[这里](docs/troubleshooting/video-green-screen.md)，右键卡死看[这里](docs/troubleshooting/ark-context-menu-hang.md)。不要先怀疑内核或关闭 SELinux。

更多问题见 [完整 FAQ](docs/getting-started/faq.md)。

## 文档地图

| 区域 | 内容 |
|---|---|
| [入门：快速开始](docs/getting-started/quick-start.md) | 最短可用路径、每步成功标准、立即回滚 |
| [入门：安装与刷写](docs/getting-started/install.md) | 预检、备份、刷入、验证、回滚，完整包与手工命令 |
| [入门：APatch Root](docs/getting-started/root-apatch.md) | 解锁 BL、APatch 初始化、Anland 授权、自备密钥修补 |
| [入门：FAQ](docs/getting-started/faq.md) | 下载选型、兼容性、常见报错、容器联网与回滚 |
| [参考：兼容性](docs/reference/compatibility.md) | 支持范围、已验证矩阵、限制、镜像对照 |
| [参考：构建](docs/reference/build.md) | 源码、工具链、配置策略、打包、验证方法 |
| [参考：Root 迁移记录](docs/reference/apatch-migration.md) | Magisk → KernelSU（失败）→ APatch 的完整记录 |
| [参考：许可与来源](docs/reference/notice.md) | GPL-2.0、上游来源、ramdisk 说明与免责声明 |
| [排障：视频绿屏](docs/troubleshooting/video-green-screen.md) | NV12 stride/slice 几何根因、补丁、验证与回滚 |
| [排障：Dolphin/Ark 右键](docs/troubleshooting/ark-context-menu-hang.md) | QProcess/forkfd 根因、补丁、验证与升级注意 |
| [排障：手写笔与息屏](docs/troubleshooting/pen-suspend.md) | ctn730 循环定位、规避方案与取舍 |
| [方法论：桌面卡死](docs/methodology/debug-desktop.md) · [视频 VA-API](docs/methodology/video-vaapi.md) | 可复用的分层定位与验证方法 |
| [全部文档索引](docs/README.md) | 按任务查找每一个文件 |
| [在线文档站](https://usre13243296.github.io/tb371fc-droidspaces/) · [llms.txt](https://usre13243296.github.io/tb371fc-droidspaces/llms.txt) | 面向浏览器和生成式搜索引擎的精简入口 |

## 来源、许可与参与

- 内核基线：[smith-dog/kernel-tb371fc](https://github.com/smith-dog/kernel-tb371fc) @ `c3df39c507c11eebb124224bd34e3ab701b6d1f3`，GPL-2.0；本仓库的改动见 [`patches/`](patches/) 与 [`configs/`](configs/)。
- 容器运行时：[Droidspaces-OSS](https://github.com/ravindu644/Droidspaces-OSS)（[官网](https://www.droidspaces.org/)）。
- Root 方案：[APatch](https://github.com/bmax121/APatch/releases/tag/11307) / KernelPatch 0.14.0。
- 本仓库与联想、高通、Droidspaces、APatch 官方均无隶属关系。完整许可见 [NOTICE](docs/reference/notice.md)。
- 欢迎提交可复现的问题报告与兼容性结果；先读 [CONTRIBUTING](CONTRIBUTING.md)，安全相关请看 [SECURITY](SECURITY.md)。

---

**English:** A 4.19.325 kernel for the Lenovo TB371FC (Xiaoxin Pad Pro 12.7 2023, SM8250) that enables Droidspaces Linux containers with APatch root. Supports **ZUI 16.0.474 only**. See the [English overview](README.en.md) or the [documentation site](https://usre13243296.github.io/tb371fc-droidspaces/en/).

---

## 作者

**宇轩tech科技**（Bilibili / 抖音同名）

- Bilibili：<https://space.bilibili.com/197907535>
- 抖音：**宇轩tech科技**
- QQ 交流群：**801154677**

欢迎关注、Star、反馈 Issue / PR，或加群交流。

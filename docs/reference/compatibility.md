# 兼容性与验证矩阵

[← 返回 README](../../README.md) · [快速开始](../getting-started/quick-start.md) · [FAQ](../getting-started/faq.md) · [安装](https://usre13243296.github.io/tb371fc-droidspaces/install/)

本文回答三个问题：**哪些设备能刷、哪些结果真的在真机上验证过、哪些已知限制不要期待。**

## 1. 支持范围（硬性条件）

| 项目 | 要求值 |
|---|---|
| 型号 | Lenovo TB371FC（小新 Pad Pro 12.7 2023） |
| SoC | Qualcomm SM8250（kona / spinel，骁龙 870） |
| 固件 | `TB371FC_CN_OPEN_USER_Q00028.1_U_ZUI_16.0.474_ST_241129`（ZUI 16.0.474） |
| Android | 14 |
| 内核页大小 | 4096 |
| boot 分区 | 96 MiB（`0x6000000`），header v2 |
| 目标槽位 | `boot_b`（镜像基于 b 槽的 boot 打包；A/B 双槽，`boot_a` 不动） |
| bootloader | 已解锁（`flash.locked=0`） |
| 内核 | `4.19.325-perf+`，非 GKI，驱动全内建 |

**不在支持范围：** 其它联想型号、TB371FC 的其它固件版本、非 4K 页设备、GKI 内核设备、没有解锁 bootloader 的设备。不要通过修改脚本、去掉校验或混刷其它固件绕过本表。

## 2. 镜像怎么选

| 镜像 | Root / ramdisk | 状态 | 说明 |
|---|---|---|---|
| `boot-APatch-4.19.325.img` | KernelPatch 0.14.0 + 原厂 ramdisk；APatch 11307；初始密钥 `droidspaces123` | **推荐，v1.1** | 适配内核 + 内嵌 Root 补丁；刷后安装 APatch 管理器、安装系统补丁并**立刻改密钥**。 |
| `boot-pure-4.19.325.img` | 原厂 ramdisk，无预设 Root | v1.1，可选 | 同内核，供 APatch 管理器或 `kptools` 自行修补；不含初始密钥。 |
| `boot-nopen-variantD.img` | Magisk 27 ramdisk | v1.0，legacy | 内核适配相同；适合明确要继续用 Magisk 27 的用户。Anland 需额外 socket 规避。 |
| `Image-4.19.325-perf+.img` | 裸内核 | v1.0，开发用 | 自行打包用；不是可直接 `fastboot flash boot` 的 boot 镜像。 |

镜像与完整 ZIP 在 [Releases](https://github.com/usre13243296/tb371fc-droidspaces/releases/tag/v1.1)，下载后核对 SHA-256（见 [安装指南](../getting-started/install.md#4-刷入)与发布页 `SHA256SUMS.txt`）。

## 3. 真机验证结果

验证时间：2026-12-12 至 2026-12-16。未特别说明的硬件项来自 **v1.0 内核 Image 的真机验证**；v1.1 的 APatch 镜像沿用同一适配内核 Image，并单独验证了 APatch Root 与 Anland 桌面路线。容器相关修复在 Debian 13 + KDE Plasma / Anland 环境验证。

| 项目 | 结果 | 验证版本 / 备注 |
|---|---|---|
| 内核启动 | ✅ `4.19.325-perf+`，多次重启正常 | v1.0 / v1.1 内核基线 |
| 开机兼容矩阵弹窗 | ✅ 无 | 配置保留 `SYSVIPC=n`、`IP6_NF_NAT=n` |
| APatch Root | ✅ APatch 11307 + KernelPatch 0.14.0；内核补丁、系统补丁 Full | **v1.1**；`su -c id` 在 `u:r:magisk:s0`，Enforcing |
| Magisk Root（legacy） | ✅ Magisk 27.0，Enforcing | v1.0 |
| Anland 桌面 | ✅ 正常渲染，无反复 Root 弹窗、无 onPause 增长、无 avc | v1.1 + APatch |
| 息屏 / 唤醒 | ✅ 请求后 `Dozing`，保持 20 秒不回弹；`Awake` 正常 | ctn730 关闭的 variant D |
| 手写笔书写 | ✅ `NVTCapacitivePen`、`Lenovo Precision Pen 3` HID 设备齐全 | 同上 |
| 手写笔无线充电 / 配对 / 电量 | ❌ 关闭 `ctn730` | 有意的取舍，见[手写笔事故记录](../troubleshooting/pen-suspend.md) |
| 显示 | ✅ 1840×2944、120 Hz，截图正常 | v1.0 |
| 触控 / 背光 | ✅ NVT 触控与 ktz8866 背光驱动初始化 | v1.0 |
| Wi-Fi | ✅ `wlan0 up`，IPv4 + IPv6 | v1.0 |
| 蓝牙 / 传感器 | ✅ 蓝牙开启；41 个传感器运行 | v1.0 |
| 音频 | ✅ `kona-qrd-snd-card`，Speaker/Mic 端口可用 | v1.0；有 1 条 soundwire suspend WARN，长时间稳定性未测 |
| 相机服务 | ✅ `cameraserver`、`vendor.camera-provider-2-4` 运行 | 未实拍 |
| 充电 | ✅ 电池服务正常 | v1.0 |
| `droidspaces check` | ✅ MUST HAVE 全过；仅 `New mount API`、`IPv6 NAT` 为 ✗ | 两项为已知限制 |
| Alpine 容器 | ✅ Alpine 3.25 启动、init=PID 1、DHCP、`ping 223.5.5.5` 2/2 | v1.0 内核路线 |
| Debian + Plasma | ✅ Droidspaces 容器 + Anland 桌面使用；视频与右键修复在 Debian 13 上验证 | 2026-12-15 / 16 |
| 资源限制 | ✅ `--memory=256M --cpus=1 --pids-limit=64` 生效 | v1.0 |
| 容器停止 / 重启 | ✅ 无残留 veth/网段，再次启动成功 | v1.0 |
| 回读校验 | ✅ 设备 `boot_b` SHA-256 与镜像一致 | v1.0 / v1.1 |
| Dolphin / Ark 右键修复 | ✅ 菜单立即弹出，压缩/解压子菜单齐全，无 `ldd` 僵尸 | Debian 13、Ark 25.04.3；见[事故记录](../troubleshooting/ark-context-menu-hang.md) |
| Chrome / VA-API 视频修复 | ✅ 720p、1080p、4K 等 9 组用例软硬解 MD5 一致，各 30/30 帧 | Media Decode 0.5.1；见[事故记录](../troubleshooting/video-green-screen.md) |

> “通过 `droidspaces check`”不等于所有可选功能都启用：`New mount API` 与 `IPv6 NAT` 明确为 ✗，只是不阻塞已经实测的这些容器路径。

## 4. 未验证与已知限制

| 项目 | 当前结论 |
|---|---|
| 相机实际成像 | 未实拍验证 |
| USB-OTG 外设 | 未验证 |
| 深度睡眠（suspend-to-RAM）与唤醒 | 未验证；已测的是息屏/唤醒路径 |
| 长时间音频稳定性 | 未验证；只确认基本端口可用 |
| systemd 258+ 发行版 | 未验证；4.19 缺 New mount API，需要 Droidspaces 的 seccomp 降级路径或 droidspaces-backports，不能宣称已支持 |
| Docker / Podman 嵌套容器 | 未验证 |
| VP8 硬解 | 未验证（测试流生成时编码器不可用）；H.264、HEVC、VP9 已测 |
| SysV IPC | `SYSVIPC` 未开启；与 AOSP 兼容矩阵要求冲突 |
| IPv6 NAT | `IP6_NF_NAT` 未开启；与 AOSP 兼容矩阵要求冲突 |
| New mount API | Linux 4.19 不提供，`droidspaces check` 该项 ✗ |
| LSPosed（Zygisk） | APatch 不内置 Zygisk，旧 LSPosed 失效；需 ZygiskNext 或等价方案，未验证 |
| `/vendor/lib/modules` 旧模块 | 驱动全内建，旧签名模块不再加载；日志中的 `module_layout` 警告属预期，冷门模块对应功能未逐个验证 |
| 其它固件 / 机型 | 不支持。OTA 或换固件后必须重新预检，不要默认兼容 |
| 超级密钥 | 推荐镜像初始值 `droidspaces123` 是公开临时值，刷完立即修改 |

### 关于内核配置的取舍

最终配置 = 社区树基线 + 三个容器必需项（`NF_TABLES`、`NETFILTER_XT_TARGET_MASQUERADE`、`CGROUP_NET_PRIO`）− `NFC_NXP_CTN730`。**刻意不开启** `SYSVIPC` 与 `IP6_NF_NAT`：它们会触发 AOSP 兼容矩阵校验失败并导致每次开机弹窗。ctn730 关闭并加入 stub 是为了规避手写笔反复重连与无法息屏；书写通路不受影响。

配置与补丁位置：

- [`configs/config-penoff.txt`](../../configs/config-penoff.txt)
- [`configs/config.diff`](../../configs/config.diff)
- [`configs/droidspaces-minimal.config`](../../configs/droidspaces-minimal.config)（探索期全量选项片段；其中 `SYSVIPC`、`IP6_NF_NAT` 在最终版已关闭，**不要**拿它当最终配置）
- [`patches/0001-ctn730-disable-stub.patch`](../../patches/0001-ctn730-disable-stub.patch)
- [`patches/vaapi-kona-512-stride-slice.patch`](../../patches/vaapi-kona-512-stride-slice.patch)（容器侧 VA 驱动补丁，**不是**内核补丁）

> `configs/config.diff` 是基线到探索期全量适配（variant C）的历史差异，包含后来被关闭的 `SYSVIPC`、`IP6_NF_NAT`；最终出货配置以 `configs/config-penoff.txt` 为准。`config-penoff.txt` 中 `CONFIG_EXTRA_FIRMWARE_DIR` 仍是构建机路径，复现时按 [BUILD 第 5 节](build.md#5-三个一定会踩的坑)改成自己的固件目录。

## 5. 源码与复现边界

| 项目 | 值 |
|---|---|
| 内核源码基线 | [`smith-dog/kernel-tb371fc`](https://github.com/smith-dog/kernel-tb371fc) @ `c3df39c507c11eebb124224bd34e3ab701b6d1f3` |
| 本仓库的内核改动 | ctn730 关闭/stub、配置收敛；补丁与最终配置在 `patches/`、`configs/` |
| 工具链 | WSL2 Ubuntu 26.04 + clang 21.1.8 + aarch64 binutils 2.46 |
| Root 改动 | KernelPatch 0.14.0（APatch 11307）或 legacy Magisk 27 ramdisk |
| 完整复现步骤 | [从零复现：方法论](build.md) |
| 许可、ramdisk 说明、来源与免责 | [许可与来源](notice.md) |

本仓库不是完整内核源码镜像；GPL 合规所需的对应源码获取方式见 [NOTICE](notice.md) 与 [BUILD](build.md)。

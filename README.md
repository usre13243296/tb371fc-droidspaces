# TB371FC Droidspaces Kernel — v1.0

Lenovo 小新 Pad Pro 12.7 (TB371FC / SM8250 / kona) 的 **4.19.325 内核 + Linux 容器支持**
预编译 boot 镜像与可复现构建方法。

> 只适用于 **Lenovo TB371FC**，且固件为 `TB371FC_CN_OPEN_USER_Q00028.1_U_ZUI_16.0.474_ST_241129`
> （ZUI 16.0.474）。刷错机型/固件可能无法开机。请先读 [INSTALL.md](INSTALL.md) 的兼容性检查。

## 下载

| 文件 | 说明 | 链接 |
|---|---|---|
| `boot-nopen-variantD.img` | 预编译 boot 镜像（96 MiB，可直接刷 `boot_b`） | [下载](https://github.com/usre13243296/tb371fc-droidspaces/releases/download/v1.0/boot-nopen-variantD.img) |
| `Image-4.19.325-perf+.img` | 裸内核（自行 repack 用） | [下载](https://github.com/usre13243296/tb371fc-droidspaces/releases/download/v1.0/Image-4.19.325-perf%2B.img) |
| `tb371fc-droidspaces-v1.0.zip` | 完整包（镜像 + 文档 + 脚本 + 补丁） | [下载](https://github.com/usre13243296/tb371fc-droidspaces/releases/download/v1.0/tb371fc-droidspaces-v1.0.zip) |
| `SHA256SUMS.txt` | 资产校验和 | [下载](https://github.com/usre13243296/tb371fc-droidspaces/releases/download/v1.0/SHA256SUMS.txt) |

> boot 镜像 SHA-256：`db159369cfc0e44a7f3cb635fc92b88c08191bb0f0510675a774c83361761bf9`
> 完整包 SHA-256：`0d89a4fd9b4de6c835bea2eeac939985a3c2af8d7e329dbd19056ba8899c2748`

## 这个包能做什么

- 让 [Droidspaces](https://droidspaces.org) 在这台平板上跑完整 Linux 容器（Alpine/Debian…，
  PID 1 为容器内 init），带 IPv4 NAT 网络、cgroup 资源限制；
- 保留 Magisk Root、SELinux Enforcing、用户数据；只写 `boot_b`，`boot_a` 原样保留；
- Android 侧：显示/触控/手写笔书写/WiFi/蓝牙/音频/相机服务/传感器/充电 均可用，
  开机无系统弹窗、可正常息屏。

## 已知取舍（务必看）

| 项目 | 状态 |
|---|---|
| 手写笔**书写** | ✅ 正常（NVT 触控通路） |
| 手写笔**无线充电 / 配对新笔 / 电量显示** | ❌ 本内核关闭了 `ctn730`（NXP WLC）驱动；原因见 [INCIDENT-pen-suspend.md](INCIDENT-pen-suspend.md) |
| SysV IPC / IPv6 NAT | ❌ 未开启（与 AOSP 兼容矩阵冲突，开启会导致每次开机系统弹窗） |
| 内核 5.2+ 的 New mount API | ❌ 4.19 不提供（`droidspaces check` 该项会显示 ✗，不阻塞基础容器） |

## 快速开始（3 步）

```powershell
# 1) 预检：型号、固件、页大小、分区大小、BL 状态，任一不符会中止
powershell -ExecutionPolicy Bypass -File .\scripts\check-device.ps1

# 2) 备份当前 boot_b（务必做，恢复用）
.\scripts\backup-boot.ps1

# 3) 刷入并自动回读校验
.\scripts\flash-boot.ps1
```

Linux/macOS 用户见 [INSTALL.md](INSTALL.md#linuxmacos)。

## 文档

| 文件 | 内容 |
|---|---|
| [INSTALL.md](INSTALL.md) | 新手向：预检 → 备份 → 刷入 → 验证 → 回滚 → 常见问题 |
| [BUILD.md](BUILD.md) | 从零复现：源码、工具链、配置、构建、打包（方法论） |
| [COMPATIBILITY.md](COMPATIBILITY.md) | 适配的设备/固件范围、已验证/未验证清单 |
| [INCIDENT-pen-suspend.md](INCIDENT-pen-suspend.md) | 手写笔反复重连 + 无法息屏 的定位过程与取舍 |
| [NOTICE.md](NOTICE.md) | 许可、来源、GPL 合规、免责声明 |
| [POST.md](POST.md) | 可直接发布到论坛/Release 的正文 |

## 校验

镜像与脚本的 SHA-256 见 [SHA256SUMS.txt](SHA256SUMS.txt)。刷入前务必核对：

```powershell
Get-FileHash .\images\boot-nopen-variantD.img -Algorithm SHA256
# 应为 db159369cfc0e44a7f3cb635fc92b88c08191bb0f0510675a774c83361761bf9
```

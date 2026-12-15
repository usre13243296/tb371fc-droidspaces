# TB371FC Droidspaces Kernel — v1.1（APatch Root）

Lenovo 小新 Pad Pro 12.7 (TB371FC / SM8250 / kona) 的 **4.19.325 内核 + Linux 容器支持**
预编译 boot 镜像与可复现构建方法。

> 只适用于 **Lenovo TB371FC**，且固件为 `TB371FC_CN_OPEN_USER_Q00028.1_U_ZUI_16.0.474_ST_241129`
> （ZUI 16.0.474）。刷错机型/固件可能无法开机。

## v1.1 变化（重要）

- **Root 从 Magisk 迁移到 APatch（KernelPatch 0.14.0）**。原因：社区内核树 v2.3 已放弃 KernelSU
  （fork 停止维护、上游不再支持非 GKI），并改用 APatch；项目现提供 APatch 支持。
- 新增 **`images/boot-APatch-4.19.325.img`**：我们的内核（`4.19.325-perf+`，含 ctn730 修复）
  + 原厂 ramdisk + 内嵌 KernelPatch（root 随镜像一起）
- 新增 **`images/boot-pure-4.19.325.img`**：同内核 + 原厂 ramdisk 的纯净 boot（无 root，自行用
  APatch 管理器修补）
- 新增 **[ROOT-GUIDE.md](ROOT-GUIDE.md)**：从解锁 BL 到 APatch root、再到刷本包的完整流程
- v1.0 的 Magisk 镜像仍保留（legacy），但推荐用 APatch。

## 解锁 BL 之后怎么刷（一句话）

**直接刷 `images/boot-APatch-4.19.325.img` 即可**，不需要先装 Magisk/KernelSU。
刷完装 APatch 管理器（11307）→ 输入超级密钥 `droidspaces123` → 点一次「安装系统补丁」→
按 `ROOT-GUIDE.md` 3.3 节授权 Anland/Droidspaces 并加一条 SELinux 规则模块。

## 下载（v1.1）

| 文件 | 说明 |
|---|---|
| `boot-APatch-4.19.325.img` | **推荐**：APatch 镜像（内核 + 原厂 ramdisk + KernelPatch 0.14.0，密钥 `droidspaces123`） |
| `boot-pure-4.19.325.img` | 纯净 boot（同内核，无 root；用 APatch 管理器 + kpimg 自行修补） |
| `boot-nopen-variantD.img` | v1.0 Magisk 镜像（legacy） |
| `Image-4.19.325-perf+.img` | 裸内核（自行打包用） |
| `tb371fc-droidspaces-v1.1.zip` | 完整包（全部镜像、文档、脚本） |
| `SHA256SUMS.txt` | 校验和 |

> `boot-APatch-4.19.325.img` SHA-256：
> `16f8aa0f92aac81d27a3e39d6b65afe0f05574e6f75409bc4bdc7c7c61bd24e0`
> `boot-pure-4.19.325.img` SHA-256：
> `33e9684d18cd16e082bdea9ff01a921cd6d49bd0cbf18f5080f965788da67486`

## 文档

| 文件 | 内容 |
|---|---|
| [ROOT-GUIDE.md](ROOT-GUIDE.md) | **解锁 BL → APatch root → 刷本包** 全流程、授权与回滚 |
| [INSTALL.md](INSTALL.md) | 刷机/验证/回滚（偏 v1.0 Magisk 版安装细节） |
| [BUILD.md](BUILD.md) | 从零复现：源码、工具链、配置、构建、打包（方法论） |
| [APATCH-MIGRATION.md](APATCH-MIGRATION.md) | 本机 Magisk → KernelSU 失败 → APatch 的完整迁移记录 |
| [COMPATIBILITY.md](COMPATIBILITY.md) | 设备/固件范围、已验证/未验证 |
| [INCIDENT-pen-suspend.md](INCIDENT-pen-suspend.md) | 手写笔反复重连 + 无法息屏 的定位与取舍 |
| [INCIDENT-ark-context-menu-hang.md](INCIDENT-ark-context-menu-hang.md) | Dolphin 右键卡死 1–2 分钟：Ark / Kerfuffle / QProcess 根因与修复 |
| [DEBUG-METHODOLOGY.md](DEBUG-METHODOLOGY.md) | 容器 Linux 桌面“右键/菜单卡死”的分层定位方法论 |
| [NOTICE.md](NOTICE.md) | 许可、来源、GPL 合规 |
| [POST.md](POST.md) | 可直接发布的正文（旧版，发布 v1.1 时可参考） |

## 桌面问题：Dolphin 右键卡死（Debian KDE / Ark）

如果 Dolphin 右键长时间无响应（约 1–2 分钟）、鼠标转圈，且桌面空白处右键正常，这不是内核或输入驱动问题：
Ark 的右键插件在同步执行 `ldd` 探测 liblzo，而本环境的 Qt QProcess 等不到子进程退出通知。

- 根因与实测：[INCIDENT-ark-context-menu-hang.md](INCIDENT-ark-context-menu-hang.md)
- 通用定位方法：[DEBUG-METHODOLOGY.md](DEBUG-METHODOLOGY.md)
- 修复脚本（容器内 root 运行，带 SHA 校验、备份和回滚）：

```bash
python3 scripts/tb371fc-fix-ark-lzo.py status
python3 scripts/tb371fc-fix-ark-lzo.py apply
pkill -x dolphin
```

## 已知取舍（务必看）

| 项目 | 状态 |
|---|---|
| 手写笔**书写** | ✅ 正常（NVT 触控通路） |
| 手写笔**无线充电 / 配对新笔 / 电量显示** | ❌ 本内核关闭 `ctn730`（它会导致无法息屏，见 INCIDENT） |
| SysV IPC / IPv6 NAT | ❌ 未开启（AOSP 兼容矩阵要求关闭，否则每次开机弹窗） |
| 内核 5.2+ 的 New mount API | ❌ 4.19 不提供（`droidspaces check` 该项 ✗，不阻塞基础容器） |
| LSPosed（Zygisk 模块） | ❌ APatch 无 Zygisk，失效；需 ZygiskNext 或等价方案 |
| 超级密钥 `droidspaces123` | ⚠ 公开的临时值，刷完请在 APatch 设置里改成自己的 |

# 文档索引

[← 返回 README](../README.md) · [在线文档站](https://usre13243296.github.io/tb371fc-droidspaces/) · [English overview](../README.en.md)

**第一次来？** 先读 [5 分钟快速开始](getting-started/quick-start.md)。不确定能不能刷？先看[兼容性硬性条件](reference/compatibility.md#1-支持范围硬性条件)。

## 我想……

| 我想…… | 去哪里 |
|---|---|
| 按最短路径安装并验证 | [5 分钟快速开始](getting-started/quick-start.md) |
| 看完整安装步骤、手工命令、回滚 | [安装与刷写](getting-started/install.md) |
| 从解锁 BL 开始，配置 APatch Root 与授权 | [APatch Root 全流程](getting-started/root-apatch.md) |
| 查下载选型、报错、容器联网、LSPosed 等问题 | [常见问题 FAQ](getting-started/faq.md) |
| 确认设备/固件是否支持、哪些已真机验证 | [兼容性与验证矩阵](reference/compatibility.md) |
| 自己编译内核、打包 boot、移植方法 | [从零复现：方法论](reference/build.md) |
| 了解为什么从 Magisk → KernelSU → APatch | [Root 迁移记录](reference/apatch-migration.md) |
| 核对 GPL 来源、ramdisk 再分发与免责声明 | [许可、来源与免责声明](reference/notice.md) |

## 故障排查

| 症状 | 根因一句话 | 文档 |
|---|---|---|
| Chrome 播放视频绿屏、紫条、花屏 | DroidSpaces Media Decode 0.5.1 把 Kona 4.19 的 512 对齐 NV12 几何改错；在容器内修 VA 驱动，不改内核 | [视频绿屏事故记录](troubleshooting/video-green-screen.md) |
| Dolphin 右键文件卡 1–2 分钟 | Ark 的 `libarchiveHasLzo()` 同步等待 `ldd`，本机 QProcess/forkfd 等不到退出通知 | [Dolphin/Ark 右键事故记录](troubleshooting/ark-context-menu-hang.md) |
| 手写笔反复重连、无法息屏 | 社区树 ctn730 驱动循环上报 attach 事件；关闭无线充电控制器，保留书写通路 | [手写笔/息屏事故记录](troubleshooting/pen-suspend.md) |

更多安装与使用问题见 [FAQ](getting-started/faq.md)。

## 方法论与事故记录

| 类型 | 文档 | 可以复用什么 |
|---|---|---|
| 事故记录 | [视频绿屏（VA-API NV12 几何）](troubleshooting/video-green-screen.md) | 从 `sizeimage` 矛盾、源码对齐常量到软/硬解 MD5 的完整证据链与本地修复 |
| 事故记录 | [Dolphin/Ark 右键卡死](troubleshooting/ark-context-menu-hang.md) | 用进程状态、GDB 栈、`SigCgt` 与对照实验区分内核/用户态 |
| 事故记录 | [手写笔重连与无法息屏](troubleshooting/pen-suspend.md) | 隔离驱动 `unbind`、对照出厂内核、保留/放弃功能的取舍 |
| 方法论 | [桌面“右键/菜单卡死”分层定位](methodology/debug-desktop.md) | uinput 真实右键复现、五件套取证、内核假设如何证伪 |
| 方法论 | [从绿屏到 VA-API 几何](methodology/video-vaapi.md) | 用 `sizeimage` 验算 stride/slice，用软/硬解 MD5 判断像素是否正确 |
| 历史归档 | [v1.0 发布文案（Magisk 27）](archive/release-post-v1.0.md) | 仅作历史参考，**不要按它安装**；当前用 v1.1 指南 |

## 全部文件

```text
docs/
├── README.md                              ← 当前文档索引
├── getting-started/
│   ├── quick-start.md                     最短上手路径（首选入口）
│   ├── install.md                         完整安装、验证、回滚与 legacy Magisk
│   ├── root-apatch.md                     解锁 BL、APatch 初始化、授权、自备密钥
│   └── faq.md                             下载选型、兼容性、Root、容器与排障问答
├── reference/
│   ├── compatibility.md                   支持范围、真机验证矩阵、限制与源码边界
│   ├── build.md                           源码、工具链、配置策略、打包、验证
│   ├── apatch-migration.md                历史：Magisk → KernelSU → APatch
│   └── notice.md                          GPL-2.0、来源、ramdisk 说明、免责声明
├── troubleshooting/
│   ├── video-green-screen.md              视频绿屏/花屏：根因、补丁、验证、回滚
│   ├── ark-context-menu-hang.md           Dolphin/Ark 右键卡死：根因、补丁、验证
│   └── pen-suspend.md                     手写笔重连/无法息屏：定位与取舍
├── methodology/
│   ├── debug-desktop.md                   容器桌面卡死的分层定位方法
│   └── video-vaapi.md                     VA-API 几何与软/硬解 MD5 验证方法
└── archive/
    └── release-post-v1.0.md               已归档的 v1.0 发布文案
```

## 仓库其它区域

| 目录 | 内容 |
|---|---|
| [`../scripts/`](../scripts/) | 预检、备份、刷写、回滚、APatch 授权、桌面/视频修复与自测脚本 |
| [`../configs/`](../configs/) | 最终内核配置 `config-penoff.txt`、探索期配置片段与差异（非最终配置，以 `config-penoff.txt` 为准） |
| [`../patches/`](../patches/) | ctn730 内核补丁、Kona 512 对齐的 VA 驱动补丁 |
| [`../site/`](../site/) | GitHub Pages 静态文档站、`robots.txt`、`sitemap.xml`、`llms.txt` |
| [`../.github/`](../.github/) | Pages 部署工作流与 Issue 表单 |

## 写作约定

- 只写经过验证的命令与结果；未验证内容明确标注“未验证 / 未测试”。
- 当前推荐路线统一为 **v1.1 + APatch 11307 + KernelPatch 0.14.0**；Magisk 27 明确标为 legacy。
- 路径以仓库（或完整包解压后的）根目录为准；文档内链接指向新的 `docs/` 结构。
- 新增或调整文档时，同步更新本索引、根 README、CHANGELOG、站内对应页面与 `llms-full.txt`，再运行链接校验。

# 许可、来源与免责声明

[← 返回 README](../../README.md) · [兼容性](compatibility.md) · [构建方法](build.md)

## 内核

- 本镜像中的 Linux 内核以 **GPL-2.0** 发布。
- 内核源码基线：[`smith-dog/kernel-tb371fc`](https://github.com/smith-dog/kernel-tb371fc)，
  提交 `c3df39c507c11eebb124224bd34e3ab701b6d1f3`。
- 本仓库对内核源码的改动附在 [`patches/`](../../patches/)：
  1. [`0001-ctn730-disable-stub.patch`](../../patches/0001-ctn730-disable-stub.patch)：新增
     `drivers/misc/ctn730_stub.c`（`CONFIG_NFC_NXP_CTN730=n` 时提供触控驱动所需的 4 个符号空实现），
     并调整 `drivers/misc/Makefile` 的条件编译；
  2. 最终配置见 [`configs/config-penoff.txt`](../../configs/config-penoff.txt)、
     [`configs/config.diff`](../../configs/config.diff) 和
     [`configs/droidspaces-minimal.config`](../../configs/droidspaces-minimal.config)。
- 构建工具链：WSL2 Ubuntu 26.04 + clang 21.1.8 + aarch64-linux-gnu binutils 2.46。
- **按 GPL-2.0 获取对应源码的方式：** 上述上游仓库的精确提交 + 本仓库 `patches/` 与 `configs/`；
  按 [从零复现：方法论](build.md) 可重建内核与 boot 镜像。本仓库不是完整内核源码的镜像。
- [`patches/vaapi-kona-512-stride-slice.patch`](../../patches/vaapi-kona-512-stride-slice.patch)
  针对容器内的 DroidSpaces Media Decode（`Re-s/droidspaces-media-decode` @ `d6b16e56`），
  **不是内核补丁**，其上游与许可以该仓库为准。

## boot 镜像与 Root 组件

- `ramdisk` 来自设备出厂固件（含 Lenovo 的 init 脚本等厂商内容）。DTB/DTBO 未修改，来自设备原厂镜像。
- **v1.1 APatch 路线**
  - `boot-pure-4.19.325.img`：适配内核 + 原厂 ramdisk，不含 Root。
  - `boot-APatch-4.19.325.img`：在 pure 基础上嵌入 KernelPatch 0.14.0；KernelPatch 来自
    [APatch 11307](https://github.com/bmax121/APatch/releases/tag/11307) 项目，初始超级密钥
    `droidspaces123` 是公开临时值，使用后请立即修改。
  - 发布资产中的 `APatch-11307.apk` 来自 APatch 官方发布，仅作同版本归档；其许可与责任以上游为准。
- **v1.0 legacy Magisk 路线**：`boot-nopen-variantD.img` 的 ramdisk 由
  [Magisk](https://github.com/topjohnwu/Magisk)（GPL-3.0）补丁以保留 Root。
- 这些镜像仅用于让同机型用户免于自行解包/重打包。**如果你在意再分发厂商 ramdisk，请只用
  `boot-pure` 或裸 `Image`，配合 [`scripts/repack-boot.py`](../../scripts/repack-boot.py)
  从你自己的设备 boot 重新打包**，步骤见 [构建方法第 7 节](build.md#7-打包只换-kernel其余逐字节保留)。
- 其它第三方组件的许可与版权归各自作者。若你是权利方并认为本仓库某项内容不宜再分发，
  请通过仓库 Issues 联系维护者处理；GPL 覆盖的内核源码部分始终可按上述方式获取。

## 商标

Lenovo、小新、Legion 等为联想公司商标；Qualcomm、Snapdragon 为高通公司商标；
Droidspaces、APatch、KernelPatch、Magisk 等名称归各自项目或权利人所有。

## 非官方关系

本项目为个人/社区非官方作品，与联想、高通、Droidspaces、APatch、KernelPatch 或 Magisk 官方均无隶属关系。
提及上游项目不代表其对本项目的认可或背书。

## 免责声明

- **刷机有风险**，可能导致无法开机、数据丢失、保修失效。请先备份，并确认机型、固件、页大小与槽位匹配。
- 本仓库与发布资产按“现状”提供，不附带任何明示或暗示担保；因使用本项目造成的任何损失由使用者自行承担。
- 请只从本仓库 Releases 或 [上游官方来源](https://github.com/smith-dog/kernel-tb371fc) 获取对应文件并校验 SHA-256；
  第三方转载或重新打包的“增强版”不在本项目验证范围内。

# 许可、来源与免责声明

## 内核

- 本镜像中的 Linux 内核以 **GPL-2.0** 发布。
- 内核源码基线：`smith-dog/kernel-tb371fc`，分支 `main`，
  提交 `c3df39c507c11eebb124224bd34e3ab701b6d1f3`。
- 本次对源码的修改只有两处，已附在 `patches/`：
  1. 新增 `drivers/misc/ctn730_stub.c`（`CONFIG_NFC_NXP_CTN730=n` 时提供触控驱动所需的
     4 个符号空实现）；
  2. `drivers/misc/Makefile` 增加对应的条件编译行。
- 内核配置见 `configs/config-penoff.txt`（与设备 `/proc/config.gz` 逐行一致）。
- 构建工具链：WSL2 Ubuntu 26.04 + clang 21.1.8 + aarch64-linux-gnu binutils 2.46。
- 按 GPL-2.0 要求，获取完整对应源码的方式：上述仓库 + 本包 `patches/` + `configs/`，
  按 `BUILD.md` 即可复现出字节可比的镜像。

## boot 镜像里的其它内容

- `ramdisk` 来自设备出厂固件（含 Lenovo 的 init 脚本等厂商内容），并已被 **Magisk**
  （GPL-3.0，<https://github.com/topjohnwu/Magisk>）打过补丁以保留 Root。
  该 ramdisk 仅用于让本机型的用户免于自行解包/重打包；**如果你在意再分发厂商 ramdisk，
  请只用本包的 `Image` 配合 `scripts/repack-boot.py` 从你自己的设备 boot 重新打包**
  （`BUILD.md` 第 7 节）。
- DTB/DTBO 未修改，来自设备原厂镜像。

## 商标

Lenovo、小新、Legion 等为联想公司商标；Qualcomm、Snapdragon 为高通公司商标。
本项目为个人/社区非官方作品，与联想、高通、Droidspaces 官方均无隶属关系。

## 免责

- 刷机有风险，可能导致无法开机、数据丢失、保修失效。**请先备份**，并确认机型/固件匹配。
- 本包按"现状"提供，不附带任何明示或暗示担保；因使用本包造成的任何损失由使用者自行承担。
- 若权利方认为本包中某项内容不宜再分发，请联系删除；内核源码部分始终可按 GPL 获取。

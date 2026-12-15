# Changelog

## 2026-12-15 — 桌面修复：Dolphin / Ark 右键卡死

- 定位：Dolphin 右键加载 Ark 的 compress/extract KFileItemAction 插件，触发
  `Kerfuffle::PluginManager::libarchiveHasLzo()` 同步执行 `ldd`；Qt 6.8.2 的 QProcess
  等不到子进程退出通知（`ldd` 变僵尸），右键被阻塞 1–2 分钟。实测与内核无关。
- 修复：`libarchiveHasLzo()` 改为直接返回 false（本机 libarchive 未链接 liblzo），恢复
  Ark 的压缩/解压右键菜单；脚本 `scripts/tb371fc-fix-ark-lzo.py`（SHA 校验/备份/revert）。
- 新增 `INCIDENT-ark-context-menu-hang.md`、`DEBUG-METHODOLOGY.md`、`scripts/uinput_mouse.c`。

## v1.1 — 2026-12-15

Root 迁移到 **APatch（KernelPatch 0.14.0）**。

### 新增

- `images/boot-APatch-4.19.325.img`：我们自己的 4.19.325-perf+ 内核（variant D）+ 原厂 ramdisk +
  KernelPatch 0.14.0。超级密钥（临时）`droidspaces123`。
- `images/boot-pure-4.19.325.img`：纯净 boot（同内核、原厂 ramdisk，无 root），供自行 APatch 修补。
- `ROOT-GUIDE.md`：解锁 BL → APatch root → 刷本包的完整指南。
- `APATCH-MIGRATION.md`：Magisk → KernelSU（失败）→ APatch 的迁移记录。
- `scripts/apatch-grant.sh`、`scripts/apatch-anland-setup.sh`：APatch 授权与 SELinux 规则模块脚本。
- `dl/apatch/APatch-11307.apk`：APatch 管理器（官方文件）。

### 变更

- 推荐 Root 方案由 Magisk 改为 APatch（社区内核树 v2.3 已放弃 KernelSU）。
- 说明：解锁 BL 后**直接刷 APatch 镜像**即可，无需先装 Magisk/KernelSU。

### 保留

- v1.0 的 `boot-nopen-variantD.img`（Magisk 27 ramdisk）仍保留，legacy。
- `INCIDENT-pen-suspend.md`、`BUILD.md`、`INSTALL.md`、`COMPATIBILITY.md`、`NOTICE.md`。

## v1.0 — 2026-12-13

首个公开版本，基于 `smith-dog/kernel-tb371fc` @ `c3df39c5`（4.19.325-perf+）。

- 配置：`NF_TABLES`、`NETFILTER_XT_TARGET_MASQUERADE`、`CGROUP_NET_PRIO`；关闭 `NFC_NXP_CTN730`
  （规避手写笔反复重连/无法息屏）；不开 SYSVIPC/IP6_NF_NAT（AOSP 兼容矩阵冲突）。
- 新增 `drivers/misc/ctn730_stub.c` 与 Makefile 条件编译。
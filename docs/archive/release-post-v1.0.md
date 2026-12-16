# 归档：v1.0 发布文案（Magisk 27）

> [!NOTE]
> 这是 **v1.0（Magisk）** 时期的发布文案，仅作历史参考。当前推荐版本是 **v1.1 + APatch 11307**：
> 请从 [README](../../README.md)、[快速开始](../getting-started/quick-start.md) 和
> [Root 指南](../getting-started/root-apatch.md) 开始。文中“Magisk”“v1.0 镜像”等描述已不再代表默认安装流程。

[← 返回文档索引](../README.md)

标题建议：

> **[Kernel] TB371FC (小新 Pad Pro 12.7 2023) 4.19.325 内核 — 支持 Droidspaces 跑 Linux 容器**

---

## 中文正文

给联想小新 Pad Pro 12.7 2023（**TB371FC**，SM8250/kona）编译的 4.19.325 内核，
目标是让 [Droidspaces](https://droidspaces.org) 能在这台平板上跑完整 Linux 容器
（Alpine/Debian，容器内 init 作 PID 1），同时保留 Magisk Root、SELinux Enforcing 和用户数据。

**只适用于 TB371FC + ZUI 16.0.474（`TB371FC_CN_OPEN_USER_Q00028.1_U_ZUI_16.0.474_ST_241129`）。**
别的机型/固件不要刷。

### 做了什么

- 基线：`smith-dog/kernel-tb371fc` @ `c3df39c5`（4.19.325，厂商树 + 驱动全内建），
  工具链 clang 21.1.8；
- 只加 3 个配置：`NF_TABLES`、`NETFILTER_XT_TARGET_MASQUERADE`、`CGROUP_NET_PRIO`；
- 刻意**没有**开 `SYSVIPC` / `IP6_NF_NAT`：AOSP 的兼容矩阵要求这两项为 `n`，
  开了会导致每次开机弹"设备内部出现了问题"；
- 关闭 `CONFIG_NFC_NXP_CTN730`（NXP 手写笔无线充电/配对芯片）：这个驱动在本机
  逆向重建得不完整，会每 0.7 秒循环上报笔连接，**导致无法息屏**。关闭后笔的**书写**
  （NVT 触控通路）完全正常，只失去笔的无线充电/配对新笔/电量显示。详见包内
  `INCIDENT-pen-suspend.md`。

### 实测

- 内核 `4.19.325-perf+`，多次重启正常；Root、SELinux、显示、触控、Wi-Fi、蓝牙、
  传感器、音频、相机服务、充电正常；开机无弹窗、可正常息屏；
- `droidspaces check` 的 MUST HAVE 全绿（仅 `New mount API` 因 4.19 无此 API 为 ✗）；
- Alpine 容器：启动、DHCP、`ping 8.8.8.8`/国内地址、`--memory/--cpus/--pids-limit`、
  停止后重启均验证通过。

### 刷入（Windows，3 步）

```powershell
# 1. 预检（型号/固件/页大小/分区大小/BL 状态，任一不符会中止）
powershell -ExecutionPolicy Bypass -File .\scripts\check-device.ps1
# 2. 备份 boot_b
powershell -ExecutionPolicy Bypass -File .\scripts\backup-boot.ps1
# 3. 刷入 + 自动回读校验
powershell -ExecutionPolicy Bypass -File .\scripts\flash-boot.ps1
```

回滚：`scripts\restore-boot.ps1`（或 `fastboot flash boot_b 你的备份.img`）。
只写 `boot_b`，`boot_a` 不动；不锁 BL、不清数据。

### 下载与校验

```
boot-nopen-variantD.img  SHA-256 db159369cfc0e44a7f3cb635fc92b88c08191bb0f0510675a774c83361761bf9
```

刷前请务必核对 SHA-256。

### 已知限制

1. 手写笔无线充电 / 配对新笔 / 电量显示不可用（书写正常）；
2. SysV IPC、IPv6 NAT 未开启（与 AOSP 兼容矩阵冲突）；
3. 4.19 没有 kernel 5.2 的 New mount API（`droidspaces check` 该项 ✗，不阻塞基础容器）；
4. `/vendor/lib/modules` 的旧签名模块不再加载（驱动已内建），日志出现
   `disagrees about version of symbol module_layout` 属正常；
5. 本机 bootloader 不支持 `fastboot boot` 临时启动，只能刷写——所以**备份是唯一退路**。

### Credits

- 内核树/大量 bring-up 工作：[smith-dog/kernel-tb371fc](https://github.com/smith-dog/kernel-tb371fc)
- 容器运行时：[Droidspaces](https://github.com/ravindu644/Droidspaces-OSS)
- 本包的改动（ctn730 stub + 配置收敛）与验证记录见仓库 `patches/`、`BUILD.md`

GPL-2.0；源码获取与再分发说明见 `NOTICE.md`。刷机风险自负。

---

## English abstract

A 4.19.325 kernel build for the **Lenovo TB371FC** (Xiaoxin Pad Pro 12.7 2023,
SM8250/kona) that enables Linux containers via **Droidspaces** while keeping
Magisk root, SELinux enforcing and user data intact.

- Base: `smith-dog/kernel-tb371fc` @ `c3df39c5` (4.19.325, all drivers built in),
  clang 21.1.8.
- Only three options added: `NF_TABLES`, `NETFILTER_XT_TARGET_MASQUERADE`,
  `CGROUP_NET_PRIO`. `SYSVIPC`/`IP6_NF_NAT` are intentionally left off because
  AOSP's compatibility matrix requires them disabled (otherwise a system dialog
  appears on every boot).
- `CONFIG_NFC_NXP_CTN730` is disabled: the reverse-engineered stylus WLC driver
  loops on this device and blocks suspend. Stylus **drawing** still works; pen
  wireless charging / pairing / battery UI does not.
- Flashing writes `boot_b` only. **Back up first**; `fastboot boot` is not
  supported on this bootloader, so a backup is the only way back.

Verified: boot, root, SELinux, display, touch, Wi-Fi, BT, sensors, audio, camera
services, charging, no boot dialog, suspend works, `droidspaces check` MUST-HAVE
all green, Alpine container with IPv4 NAT and cgroup limits.

License: GPL-2.0 (kernel). See `NOTICE.md` for source and redistribution notes.

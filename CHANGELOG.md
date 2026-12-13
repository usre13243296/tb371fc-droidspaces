# Changelog

## v1.0 — 2026-12-13

首个公开版本，基于 `smith-dog/kernel-tb371fc` @ `c3df39c5`（4.19.325-perf+）。

### 内核

- 新增 `drivers/misc/ctn730_stub.c`：`CONFIG_NFC_NXP_CTN730=n` 时提供触控驱动依赖的
  `check_tp_state` / `ctn730_notifier_register` / `ctn730_notifier_unregister` /
  `is_stylus_attached` 空实现；
- `drivers/misc/Makefile`：按配置选择真实驱动或 stub；
- 配置（相对基线）：
  - `+ CONFIG_NF_TABLES`, `+ NF_TABLES_INET/IPV4/IPV6`
  - `+ CONFIG_NETFILTER_XT_TARGET_MASQUERADE`
  - `+ CONFIG_CGROUP_NET_PRIO`
  - `- CONFIG_NFC_NXP_CTN730`（规避手写笔反复重连/无法息屏）
  - 未开 `SYSVIPC` / `IP6_NF_NAT`（AOSP 兼容矩阵要求为 n）

### 修复

- 修复手写笔反复重连导致系统无法息屏（ctn730 状态机死循环）；
- 避免开启 SYSVIPC/IPv6 NAT 引起的每次开机系统弹窗。

### 已知问题

- 手写笔无线充电 / 配对新笔 / 电量显示不可用（书写正常）；
- 4.19 无 kernel 5.2 的 New mount API；
- 旧 `/vendor/lib/modules` 签名模块不再加载（驱动已内建）。

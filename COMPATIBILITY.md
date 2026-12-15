# 兼容性与验证矩阵

## 适用设备

| 项目 | 值 |
|---|---|
| 型号 | Lenovo TB371FC（小新 Pad Pro 12.7 2023） |
| SoC | Qualcomm SM8250（kona / spinel，骁龙 870） |
| 固件 | `TB371FC_CN_OPEN_USER_Q00028.1_U_ZUI_16.0.474_ST_241129`（ZUI 16.0.474） |
| Android | 14 |
| 内核页大小 | 4096 |
| boot 分区 | 96 MiB（`0x6000000`），header v2 |
| 槽位 | `_b`（镜像基于 b 槽的 boot 打包；A/B 双槽） |
| bootloader | 已解锁 |
| Root | Magisk（镜像保留设备原 ramdisk，不改变 Root 方案） |

**不在支持范围**：其它联想型号、TB371FC 的其它固件版本、4K 页以外的内核、GKI 内核设备。

## 实测验证（2026-12-12 ~ 13，真机）

| 项目 | 结果 |
|---|---|
| 内核启动 | ✅ `4.19.325-perf+`，多次重启正常 |
| Root / SELinux | ✅ Magisk 27.0，`Enforcing` |
| 开机弹窗 | ✅ 无（AOSP 兼容矩阵校验通过） |
| 息屏 / 唤醒 | ✅ `Dozing` / `Awake`，息屏保持 20 秒不回弹 |
| 手写笔书写 | ✅ `NVTCapacitivePen`、`Lenovo Precision Pen 3` HID 设备齐全 |
| 手写笔充电/配对/电量 | ❌ 本版关闭 `ctn730`（见 `INCIDENT-pen-suspend.md`） |
| 显示 | ✅ 1840×2944、120 Hz，截图正常 |
| 触控 / 背光 | ✅ NVT 触控与 ktz8866 背光驱动初始化 |
| Wi-Fi | ✅ `wlan0 up`，IPv4 + IPv6 |
| 蓝牙 / 传感器 | ✅ 蓝牙 ON；41 个传感器运行 |
| 音频 | ✅ `kona-qrd-snd-card`，Speaker/Mic 端口可用（有 1 条 soundwire suspend WARN） |
| 相机服务 | ✅ `cameraserver`、`vendor.camera-provider-2-4` 运行（未实拍） |
| 充电 | ✅ 电池服务正常 |
| `droidspaces check` | ✅ MUST HAVE 全过；仅 `New mount API`、`IPv6 NAT` 为 ✗ |
| 容器 | ✅ Alpine 3.25 启动、init=PID 1、DHCP、`ping 223.5.5.5` 2/2 |
| 资源限制 | ✅ `--memory=256M --cpus=1 --pids-limit=64` 生效 |
| 容器停止/重启 | ✅ 无残留 veth/网段，再次启动成功 |
| 回读校验 | ✅ 设备 `boot_b` SHA-256 与镜像一致 |

## 未验证 / 已知限制

- 相机实际成像、USB-OTG 外设、深度睡眠（suspend-to-RAM）唤醒、长时间音频稳定性；
- systemd 258+ 发行版（4.19 缺 New mount API，需 Droidspaces 的 seccomp 降级路径，
  或 droidspaces-backports，未测试）；
- Docker/Podman 嵌套容器（未测试）；
- SysV IPC（`ipcs`/共享内存）与 IPv6 NAT 未开启（与 AOSP 兼容矩阵冲突）；
- `/vendor/lib/modules` 的旧签名模块不再加载（驱动已内建），冷门模块对应功能未逐个验证。

## 与其它镜像的关系

| 镜像 | 说明 |
|---|---|
| `boot-nopen-variantD.img` | **推荐**：无弹窗、可息屏、笔可书写、容器可用 |
| 内核源码树 | `smith-dog/kernel-tb371fc` @ `c3df39c507c11eebb124224bd34e3ab701b6d1f3` |
| 我们的改动 | `patches/0001-ctn730-disable-stub.patch` + `configs/config-penoff.txt` |
## Root 方案（v1.1）

- 推荐：**APatch 11307 + KernelPatch 0.14.0**，镜像 `boot-APatch-4.19.325.img`（见 ROOT-GUIDE.md）。
- 备选：Magisk 27（v1.0 legacy 镜像 `boot-nopen-variantD.img`）。
- KernelSU：社区树 v2.3 已放弃；实测本机 `ksud` 用户态无法自举，不再支持。

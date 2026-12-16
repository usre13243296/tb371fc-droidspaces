# 事故记录：手写笔反复重连 + 无法息屏（已定位、已在默认镜像中规避）

[← 返回 README](../../README.md) · [FAQ](../getting-started/faq.md) · [兼容性](../reference/compatibility.md)

日期：2026-12-12
影响内核：`4.19.325-perf+`（社区树 smith-dog/kernel-tb371fc，含/不含 Droidspaces 选项均复现）
状态：**已在 variant D（v1.1 的 `boot-APatch-4.19.325.img`、`boot-pure-4.19.325.img` 与 v1.0 legacy `boot-nopen-variantD.img` 共用同一适配内核）中规避**；出厂内核完全正常。

## 症状

1. 屏幕无法息屏：按电源键 / `input keyevent 223` 后仍为 `Awake`；
2. 手写笔反复"跳连接"：系统反复弹出笔连接/断开提示，SurfaceFlinger 持续刷
   `isStylusTargetLayer notifyTargetLayerDisconnect`；
3. 与笔是否磁吸在平板上无关（用户实测拿开、磁吸都反复跳动）。

## 定位过程与证据

**第一步：排除电源/显示驱动**

```
mWakefulness=Awake      # 请求息屏后
mWakeLockSummary=0x0    # 没有任何 wakelock
```

无 wakelock 却无法休眠 → 说明有持续事件在阻止睡眠。

**第二步：找到事件源**

内核日志每 ~0.7 s 循环一次：

```
ctn730: ctn730_parse_message: pen_mac: 70:61:EE:A5:AD:2B
ctn730: ctn730_dev_irq_handler: recieve 46 01 00
ctn730: ctn730_parse_message: status rf_off
ctn730: ctn730_dev_irq_handler: recieve 50 01 00
ctn730: ctn730_parse_message: status detecting
i2c_geni 984000.i2c: i2c error :-107
ctn730: ctn730_i2c_send: i2c_master_send retried ok
```

用户态同步出现 `PEN_ATTACH_CHANGED` 广播风暴。

**第三步：隔离实验（决定性）**

```
echo 0-0028 > /sys/bus/i2c/drivers/ctn730/unbind
input keyevent 223        →  mWakefulness=Dozing   ✅
```

解绑驱动后息屏立即恢复 → 根因是 **ctn730 驱动**。

**第四步：对照出厂内核**

刷回出厂 `boot_b`（4.19.157）后：`dmesg | grep -c ctn730` 10 秒内 0 条增长，
息屏/唤醒正常 → 确认是社区内核树的 **ctn730 驱动回归**，与我们新增的 3 个
Droidspaces 选项（`NF_TABLES`/`XT_MASQUERADE`/`CGROUP_NET_PRIO`）无关。

## 根因分析

`ctn730` 的 Kconfig 描述为 **"NXP CTN730 NFC WLC device"**——它是手写笔的
**无线充电/配对/电量**控制器。该驱动在社区树中是按原厂二进制**逆向重建**的状态机
（源码内大量 `_Static_assert(offsetof(...) == 0x064, ...)` 布局校验、`stock 0x8883f98`
之类的注释），与 4.19.325 基座配合时握手无法收敛，在
`rf_off → detecting → attach` 之间无限循环，每次循环都上报 attach 事件，
既造成"反复跳连接"，又让系统始终有输入事件而无法进入休眠。

## 规避方案（variant D）

编译时关闭 `CONFIG_NFC_NXP_CTN730`，并新增 `drivers/misc/ctn730_stub.c` 提供
触控驱动所需的 4 个符号（`check_tp_state` / `ctn730_notifier_register` /
`ctn730_notifier_unregister` / `is_stylus_attached`），语义为"没有 CTN730 芯片"：

```
is_stylus_attached()  -> 0
check_tp_state()      -> 1   （真实驱动无 i2c client 时同样返回 1）
notifier register/unregister -> 空操作
```

**保留**：手写笔书写输入（由触控控制器 `NVTCapacitivePen` + 已配对的
"Lenovo Precision Pen 3" HID 设备提供，实测设备节点齐全）。
**失去**：笔的无线充电、配对新笔、电量/连接状态显示（即原来反复弹通知的那套功能）。

variant D 实测：

| 检查 | 结果 |
|---|---|
| `dmesg \| grep ctn730` | 0 条（10 秒窗口） |
| `PEN_ATTACH_CHANGED` 广播 | 0 条 |
| 息屏 | `Dozing`，保持 20 秒不回弹 |
| 唤醒 | `Awake` 正常 |
| 输入设备 | `NVTCapacitivePen`、`NVTCapacitiveTouchScreen`、`Lenovo Precision Pen 3 Consumer Control/Mouse` 均在 |
| VINTF 弹窗 | 0 条 `Vendor interface is incompatible` |
| droidspaces check | 与 variant C 相同（仅 New mount API、IPv6 NAT 未过） |
| 容器 | Alpine 启动、DHCP、`ping 223.5.5.5` 2/2 |

## 如果要恢复笔的充电/配对功能

1. 用 `scripts/restore-boot.ps1` 临时刷回你的原始 `boot_b` 备份（或完整出厂 boot）→ 配对/查看电量后再刷回本内核；
2. 或等待彻底修复：需要把 `ctn730.c` 状态机与这支笔的真实握手时序对齐（例如
   对照原厂 `ctn730.ko`/内核反汇编逐指令修正），工作量大且需要反复真机验证。

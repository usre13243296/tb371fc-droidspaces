> **v1.1 起推荐 APatch Root**：请先看 [ROOT-GUIDE.md](ROOT-GUIDE.md)（解锁 BL → APatch → 刷本包）。本文档其余部分偏 v1.0 的 Magisk 安装流程。

# 安装指南（新手向）

> 本文假定你有一台 **Lenovo TB371FC**（小新 Pad Pro 12.7 2023，SM8250），
> 已解锁 bootloader，Windows 电脑上装了 adb/fastboot。
> 全程只写 `boot_b`，不动其它分区、不清数据、不重新锁 BL。

## 0. 兼容性预检（必须先做）

| 检查项 | 期望值 |
|---|---|
| 型号 | `TB371FC` |
| 固件 | `TB371FC_CN_OPEN_USER_Q00028.1_U_ZUI_16.0.474_ST_241129` |
| 内核页大小 | 4096 |
| `boot_b` 分区大小 | 100663296 字节（96 MiB） |
| bootloader | 已解锁（`flash.locked=0`） |
| 当前槽位 | `_b` |

一条命令检查（不写入任何东西）：

```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\check-device.ps1
```

全部通过再继续。任何一项不符请停止——不同固件的内核/DTB 组合可能直接无法开机。

## 1. 备份（必须）

```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\backup-boot.ps1
```

脚本会 `dd` 出 `boot_b`（以及 `boot_a`/`dtbo_b`/`vbmeta_b`），拉到 `backup\`，
并打印设备端与本地 SHA-256 以便核对。**恢复全靠它，别跳过。**

手工版：

```powershell
adb shell "su -c 'dd if=/dev/block/by-name/boot_b of=/data/local/tmp/boot_b.img bs=1M'"
adb pull /data/local/tmp/boot_b.img .\backup\my-boot_b.img
adb shell "su -c 'sha256sum /data/local/tmp/boot_b.img'"
Get-FileHash .\backup\my-boot_b.img -Algorithm SHA256
```

## 2. 校验镜像

```powershell
Get-FileHash .\images\boot-nopen-variantD.img -Algorithm SHA256
```

应为：

```
DB159369CFC0E44A7F3CB635FC92B88C08191BB0F0510675A774C83361761BF9
```

不符合就不要刷。

## 3. 刷入

```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\flash-boot.ps1
```

脚本流程：进 bootloader → `fastboot flash boot_b` → 重启 → 等开机 →
从设备回读 `boot_b` 的 SHA-256 与镜像比对。

手工版：

```powershell
adb reboot bootloader
fastboot flash boot_b .\images\boot-nopen-variantD.img
fastboot reboot
```

### Linux/macOS

```bash
adb reboot bootloader
fastboot flash boot_b images/boot-nopen-variantD.img
fastboot reboot
# 回读校验
adb shell "su -c 'dd if=/dev/block/by-name/boot_b bs=1M 2>/dev/null | sha256sum'"
```

## 4. 刷后验证

```bash
adb shell uname -a
# 期望：Linux localhost 4.19.325-perf+ ... aarch64

adb shell su -c "id; getenforce; magisk -V"
# 期望：uid=0(root) …；Enforcing；27000（你原来的 Magisk 版本）

adb shell su -c "dmesg | grep -c ctn730"
# 期望：0（手写笔 WLC 驱动已关闭，不会刷屏）

adb shell input keyevent 223 && sleep 5
adb shell dumpsys power | grep mWakefulness
# 期望：Dozing（能正常息屏）
```

Droidspaces 要求检查：

```bash
adb push droidspaces-arm64 /data/local/tmp/droidspaces
adb shell "su -c 'chmod 755 /data/local/tmp/droidspaces; /data/local/tmp/droidspaces check'"
```

`[MUST HAVE]` 应全绿；`New mount API` 与 `IPv6 NAT support` 会是 ✗，这是本内核的已知限制。

## 5. 回滚（任何异常时）

```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\restore-boot.ps1
```

或手工：

```powershell
adb reboot bootloader
fastboot flash boot_b .\backup\my-boot_b.img
fastboot reboot
```

设备是 A/B 双槽，`boot_a` 从未被修改。若 boot_b 完全无法启动：
在 bootloader 里 `fastboot --set-active=a` 切到另一槽，或重刷备份。

## 6. 常见问题

**Q: 开机出现"设备内部出现了问题"弹窗？**
说明刷的不是本包的镜像（本包已按 AOSP 兼容矩阵关掉 `SYSVIPC`/`IP6_NF_NAT`），
或者你的固件版本不同。刷回备份。

**Q: 系统日志里 `wlan: disagrees about version of symbol module_layout`？**
正常。本内核把 WiFi/音频/显示等驱动全部内建，`/vendor` 里的旧签名模块不再加载。

**Q: 手写笔能写字，但不显示电量/不能无线充电？**
本内核关闭了 `ctn730` 芯片驱动（它在本机上会死循环并导致无法息屏）。
需要充电或配对新笔时，临时刷回出厂 boot，配好后再刷回来。

**Q: 容器 `ping` 不通？**
容器里的发行版需要自己启动 DHCP 客户端（例如 Alpine：`udhcpc -i eth0`），
Droidspaces 只负责宿主侧 NAT。可先 `ip -4 addr` 看是否拿到 172.28.x.x。

**Q: 能刷到别的联想平板吗？**
不能。boot 镜像包含本机 DTB 与 Magisk ramdisk，只匹配 TB371FC + 上述固件。

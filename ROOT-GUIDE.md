# Root 指南：解锁 BL → APatch → 刷入本包

> 适用：Lenovo TB371FC（小新 Pad Pro 12.7 2023），固件 `TB371FC_CN_OPEN_USER_Q00028.1_U_ZUI_16.0.474_ST_241129`。
> **先回答最容易混淆的问题**：解锁 BL 之后**直接刷我们的 APatch 镜像**即可，不需要先装 Magisk/KernelSU。
> 我们的 `boot-APatch-4.19.325.img` 已经把 KernelPatch（root 内核补丁）和内核一起打包好了，root 随镜像一起到位；
> 只需再装 APatch 管理器、输入超级密钥、点一次「安装系统补丁」，然后授权 App。

---

## 0. 三种 Root 方案，怎么选

| 方案 | 刷入的镜像 | 还要做什么 | 评价 |
|---|---|---|---|
| **APatch（推荐，新的默认）** | `images/boot-APatch-4.19.325.img` | 装 APatch 管理器 → 输入超级密钥 → 安装系统补丁 → 授权 App + 一条 SELinux 规则模块 | 已验证：Anland 桌面稳定、`su` 正常 |
| APatch 自行修补 | `images/boot-pure-4.19.325.img` + APatch 管理器 | 在 APatch 里选「选择并修补一个文件」，用你自己的超级密钥 | 不想用内置密钥时用 |
| Magisk（旧版 v1.0，legacy） | `images/boot-nopen-variantD.img` | 装 Magisk 27 App；Anland 需额外 `anland-magisk-sock` 模块 + 关闭 Anland 授权通知 | 能用，但 Anland 需要额外规避 Magisk 的 su 上下文问题 |

> 为什么不再是 KernelSU：社区 `smith-dog/kernel-tb371fc` 在 v2.3（2026-12-13）已放弃 KernelSU（fork 停止维护、上游 KernelSU 不再支持非 GKI），并迁移到 APatch/KernelPatch。我实测 KernelSU 的 `ksu.ko` 能加载，但 `ksud` 用户态自举在这台机器的 ROM 上不工作（项目自己的 kspatched 镜像也一样）。

---

## 1. 解锁 Bootloader（如果已经解锁，直接跳到第 2 节）

> ⚠️ **解锁会清空全部用户数据**（恢复出厂状态），并可能影响保修、部分支付/银行类检测。请先备份照片、微信等数据。解锁后无法回到"未解锁"的干净状态（即使重新上锁也有解锁记录）。

1. 设置 → 关于平板 → 连点「版本号」开启开发者选项；
2. 开发者选项里打开 **USB 调试** 和 **OEM 解锁**；
3. 电脑连 USB，确认 `adb devices` 能看到设备；
4. 进入 bootloader 并解锁：

```powershell
adb reboot bootloader
fastboot devices
fastboot flashing unlock
# 屏幕上出现确认提示时，用音量键选 "Unlock" / "Yes"，电源键确认
fastboot getvar unlocked
# 期望：unlocked: yes
fastboot reboot
```

如果 `fastboot flashing unlock` 返回 `unknown command`，说明该 bootloader 用的是厂商自己的解锁方式（例如 `fastboot oem unlock` 或需要厂商解锁工具/账号），**不要盲试其它隐藏命令**，以联想官方解锁流程为准。

解锁完成后 `ro.boot.flash.locked=0`、`ro.boot.verifiedbootstate=orange`（本机即如此）。
之后每次开机可能看到一段"设备已解锁"的启动警告，属正常现象——**不要重新锁 BL**。

---

## 2. 解锁后先确认设备状态 & 备份

```powershell
adb shell getprop ro.product.model          # TB371FC
adb shell getprop ro.build.display.id       # ...ZUI_16.0.474...
adb shell getconf PAGE_SIZE                 # 4096
adb shell getprop ro.boot.slot_suffix       # _b（本指南按 boot_b 写）
fastboot getvar unlocked                    # yes
```

强烈建议先备份 `boot_b`（回滚用）：

```powershell
adb shell "su -c 'dd if=/dev/block/by-name/boot_b of=/data/local/tmp/boot_b.img bs=1M'"
adb pull /data/local/tmp/boot_b.img .\backup\boot_b-$(Get-Date -Format yyyyMMdd)-orig.img
```

（若设备当前没有 root，解锁后先刷一次本包的 APatch 镜像即可获得 root，再回来备份也可以；备份命令只需在刷机前有 `su` 时执行。）

更省事：用包内 `scripts\backup-boot.ps1`（需要 root）。

---

## 3. 推荐路线：直接刷 APatch 镜像

### 3.1 刷入

```powershell
# 校验镜像（应等于 16f8aa0f...24e0）
Get-FileHash .\images\boot-APatch-4.19.325.img -Algorithm SHA256

adb reboot bootloader
fastboot flash boot_b .\images\boot-APatch-4.19.325.img
fastboot reboot
```

镜像内容：我们的内核 `4.19.325-perf+`（variant D：ctn730 关闭）+ 原厂 ramdisk + KernelPatch 0.14.0（超级密钥哈希已嵌入）。
**只写 `boot_b`，`boot_a` 不动。**

> 刷完后这个镜像本身就能提供 root；如果之前装过 Magisk，它的 App 已经没有内核侧支持了，可在 APatch 工作后卸载 Magisk 管理器。

### 3.2 装 APatch 管理器并完成初始化

1. 安装 **APatch 11307**（对应 KernelPatch 0.14.0）：
   - 官方发布页：<https://github.com/bmax121/APatch/releases/tag/11307>，文件 `APatch_11307_6ccd02f_HEAD-release-signed.apk`
   - 或本包 `dl/apatch/APatch-11307.apk`（与官方同文件，sha256 `ebe74d0c…`）
   ```powershell
   adb install .\dl\apatch\APatch-11307.apk
   ```
2. 打开 APatch：
   - 进入时若要求输入**超级密钥**，输入：`droidspaces123`
   - 首页「内核补丁」应显示 **工作中 · 0.14.0 (11307) · LKM/Full**
   - 「系统补丁」如果显示**未安装**，点右侧「安装」，等它变成 **Full**（这一步安装 APatch 的用户态 `/data/adb/ap`）
3. **立刻修改超级密钥**：APatch 设置 → 超级密钥 → 改成你自己的（`droidspaces123` 是公开的临时值）。

### 3.3 授权 App + 装 SELinux 规则模块

Anland 与 Droidspaces 的 `su` 需要允许，并且要用 `magisk` 上下文 + 一条 socket 规则（否则 Anland 会报 "Socket Not Found" 或反复要 root）：

- 最简单：用包内脚本（已 root 时）：
  ```powershell
  adb push .\scripts\apatch-anland-setup.sh /data/local/tmp/
  adb shell "su -c 'sh /data/local/tmp/apatch-anland-setup.sh'"
  adb reboot
  ```
  脚本会：
  1. 写 `/data/adb/ap/package_config`，给 `com.anland.consumer`(10277) 与 `com.droidspaces.app`(10275) 授权，`sctx=u:r:magisk:s0`；
  2. 建模块 `/data/adb/modules/anland-apatch-sock/`，`sepolicy.rule` 放 `allow untrusted_app magisk unix_stream_socket { read write }`。
- 或者手动在 APatch 的「超级用户」页授权这两个 App（su 上下文选 **magisk** 而不是默认的 app 上下文），并在 APatch 的模块页安装同内容的 `sepolicy.rule` 模块。

重启后 Droidspaces 模块脚本会由 APatch 执行，`droidspaces daemon` 自启。

### 3.4 想用自己的超级密钥？自行修补纯内核镜像

`images/boot-pure-4.19.325.img` 是「我们的内核 + 原厂 ramdisk」的纯净 boot（无 root 代码）。两种修补方式：

- **APatch 管理器**：安装 APatch App → 首页「安装」→「选择并修补一个文件」→ 选 `boot-pure-4.19.325.img` → 设置你自己的超级密钥 → 产物 `kernelsu_patched_*.img`（APatch 里叫 apatch patched）→ `fastboot flash boot_b` 它。
- **命令行**（`kptools` 与 `kpimg` 在 APatch APK 里）：
  ```bash
  kptools -p -i boot-pure.img -k kpimg -S <你的超级密钥> -o boot-apatch.img
  ```

---

## 4. 备选：Magisk 路线（v1.0 legacy）

只有你想继续用 Magisk 时才走这条：

```powershell
fastboot flash boot_b .\images\boot-nopen-variantD.img   # 我们的内核 + Magisk 27 的 ramdisk
# 开机后安装 Magisk 27 App（/sdcard/Download/Magisk27.0.apk 或本机已有）
```
然后给 Anland 修 Magisk 的 su 上下文问题（细节见 `INCIDENT-pen-suspend.md` 与 `MIGRATION-MAGISK-to-APATCH.md`）：
- 装 Magisk 模块 `anland-magisk-sock`：`service.sh` 在开机后执行 `magiskpolicy --live "allow untrusted_app magisk unix_stream_socket { read write }"`；
- 关闭 Anland 的 Magisk 授权通知（免 toast 刷屏）。

---

## 5. 刷后验证

```bash
adb shell uname -r                      # 4.19.325-perf+
adb shell su -c "id; getenforce"        # uid=0(root) ...；Enforcing
adb shell su -c "ps -A | grep 'droidspaces daemon'"
adb shell su -c "droidspaces check"     # MUST HAVE 全绿；仅 New mount API、IPv6 NAT 为 ✗
```

打开 Droidspaces App → 启动 debian 容器 → 点「Anland」Launch，应看到 Plasma 桌面且没有反复的 root 提示；10 秒内 `logcat | grep onPause` 应无新增。

---

## 6. 回滚

- 回到 Magisk 路线：刷 `images/boot-nopen-variantD.img` + 重装 Magisk 27 App（`/data/adb/magisk` 旧数据还在）。
- 回到完全原厂：刷你自己的原始 `boot_b` 备份（本包 `backup/` 里是这台机器出厂时的备份）。
- 卸载 APatch：APatch App → 首页「卸载」（会恢复它记录的原始 boot），或直接 fastboot 刷回备份。

---

## 7. 常见问题

- **APatch 打开后提示「未安装」/「需要超级密钥」**：确认刷的是 `boot-APatch-4.19.325.img` 且 APatch 版本为 11307；超级密钥先试 `droidspaces123`。
- **Anland 弹出 "Socket Not Found"**：`package_config` 里 Anland 的 `sctx` 不是 `u:r:magisk:s0`（默认的 `u:r:untrusted_app:s0` 会因 SELinux 无法访问 `/data/local/Droidspaces/Net/`），按 3.3 改回。
- **Anland 反复要 root / 反复重连**：缺少 `anland-apatch-sock` 模块的 socket 规则，按 3.3 安装并重启。
- **LSPosed 失效**：Magisk 的 Zygisk 组件在 APatch 下不存在；需要 ZygiskNext 或等价的 KernelPatch Zygisk 方案。
- **能刷到别的机型/固件吗**：不能。boot 镜像含本机 DTB 与固件 ramdisk，只匹配 TB371FC + ZUI 16.0.474。

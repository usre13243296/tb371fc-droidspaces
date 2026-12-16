# TB371FC Droidspaces Kernel

**A 4.19.325 kernel for the Lenovo TB371FC (Xiaoxin Pad Pro 12.7 2023) that enables [Droidspaces](https://www.droidspaces.org/) Linux containers on Android, with APatch root included.**

[中文说明](README.md) · [Documentation site](https://usre13243296.github.io/tb371fc-droidspaces/en/) · [Latest release](https://github.com/usre13243296/tb371fc-droidspaces/releases/latest) · [Compatibility](docs/reference/compatibility.md) · [FAQ (Chinese)](docs/getting-started/faq.md)

> [!WARNING]
> **Supported configuration only:** Lenovo TB371FC / SM8250 (Snapdragon 870, kona), Android 14 / **ZUI 16.0.474** (`TB371FC_CN_OPEN_USER_Q00028.1_U_ZUI_16.0.474_ST_241129`), 4K pages, unlocked bootloader, active slot `_b`. Do not flash another model or firmware. Flashing writes `boot_b` only. Back up first; flashing is at your own risk.

## At a glance

| Item | Value |
|---|---|
| Device | Lenovo TB371FC — Xiaoxin Pad Pro 12.7 (2023), SM8250 / kona |
| Firmware | ZUI 16.0.474, Android 14, build `TB371FC_CN_OPEN_USER_Q00028.1_U_ZUI_16.0.474_ST_241129` |
| Kernel | `4.19.325-perf+`, non-GKI, all drivers built in |
| Kernel source base | `smith-dog/kernel-tb371fc` @ `c3df39c507c11eebb124224bd34e3ab701b6d1f3` (GPL-2.0) |
| Recommended root | **APatch 11307 + KernelPatch 0.14.0** (Full) |
| Recommended image | `boot-APatch-4.19.325.img` — adapted kernel + stock ramdisk + KernelPatch |
| Legacy alternative | `boot-nopen-variantD.img` — same kernel family with Magisk 27 ramdisk (v1.0) |
| Container runtime | Droidspaces; Alpine 3.25 and a Debian 13 + Plasma desktop path were tested |

## What it enables

- Rootless-container barriers removed: the kernel has the namespace, IPC/mqueue, cgroup, netfilter and NAT options required by Droidspaces. The `droidspaces check` **MUST HAVE** items pass.
- Full Linux userspaces run as containers with their own init PID 1 — tested with Alpine and Debian + Plasma through Anland.
- APatch root replaces Magisk/KernelSU in v1.1; `su` runs in the `magisk` SELinux context while the system stays Enforcing.
- Two additional fixes live **inside the Debian container**, not in the kernel: the Ark/Dolphin context-menu hang fix and the Chrome VA-API green-screen fix.

## Known limitations

| Limitation | Practical impact |
|---|---|
| `ctn730` stylus wireless-charging driver is disabled | Stylus **drawing works**. Wireless charging, pairing a new pen and battery display do not. This avoids a suspend-blocking interrupt loop. |
| `SYSVIPC` and `IP6_NF_NAT` are intentionally off | SysV IPC and IPv6 NAT are unavailable. Enabling them breaks the AOSP compatibility matrix and causes a boot warning. |
| No New mount API on Linux 4.19 | `droidspaces check` marks this item ✗; tested basic containers still work. |
| No Zygisk under APatch | LSPosed does not work without ZygiskNext or an equivalent solution. |
| Public temporary superkey | The APatch image ships with `droidspaces123`. Change it in APatch settings immediately after setup. |
| Untested areas | Camera capture, USB-OTG, deep-sleep wake, long-run audio, Docker/Podman in a container, systemd 258+, VP8 hardware decode. |

See the full verified matrix and evidence in [COMPATIBILITY](docs/reference/compatibility.md).

## Download v1.1

Release page: <https://github.com/usre13243296/tb371fc-droidspaces/releases/tag/v1.1>

| Asset | Purpose | SHA-256 |
|---|---|---|
| [`tb371fc-droidspaces-v1.1.zip`](https://github.com/usre13243296/tb371fc-droidspaces/releases/download/v1.1/tb371fc-droidspaces-v1.1.zip) | Recommended complete package: images, scripts, docs and APatch manager | `7a25f20f20d8f945e9360844bd81e82a82d6c9864ecd9241067e9e856d0be3b5` |
| [`boot-APatch-4.19.325.img`](https://github.com/usre13243296/tb371fc-droidspaces/releases/download/v1.1/boot-APatch-4.19.325.img) | Recommended boot image: adapted kernel + stock ramdisk + KernelPatch 0.14.0 | `16f8aa0f92aac81d27a3e39d6b65afe0f05574e6f75409bc4bdc7c7c61bd24e0` |
| [`boot-pure-4.19.325.img`](https://github.com/usre13243296/tb371fc-droidspaces/releases/download/v1.1/boot-pure-4.19.325.img) | Same kernel with stock ramdisk and no root; patch it yourself with APatch | `33e9684d18cd16e082bdea9ff01a921cd6d49bd0cbf18f5080f965788da67486` |
| [`APatch-11307.apk`](https://github.com/usre13243296/tb371fc-droidspaces/releases/download/v1.1/APatch-11307.apk) | APatch 11307 manager | `ebe74d0c404d438bae4a3195708463ec70e9e4e54450b51a991cc9e735e57be5` |

Boot images and the full ZIP are distributed as **GitHub Release assets**, not stored in this Git tree. Extract the full ZIP first and run commands from its root (the extracted folder contains `images/`, `scripts/` and `docs/`).

The legacy v1.0 assets (`boot-nopen-variantD.img` with Magisk 27 and the raw kernel image) remain at <https://github.com/usre13243296/tb371fc-droidspaces/releases/tag/v1.0>.

## Quick start (Windows, if the tablet already has root)

```powershell
# Run from the extracted v1.1 package root.
powershell -ExecutionPolicy Bypass -File .\scripts\check-device.ps1
powershell -ExecutionPolicy Bypass -File .\scripts\backup-boot.ps1
powershell -ExecutionPolicy Bypass -File .\scripts\flash-boot.ps1

# After reboot: install APatch 11307, open it with the temporary superkey
# droidspaces123, install the "system patch" when prompted, then immediately
# change the superkey in APatch settings.
adb install .\APatch-11307.apk

# Grant Anland/Droidspaces and install the APatch socket SELinux rule module.
adb push .\scripts\apatch-anland-setup.sh /data/local/tmp/
adb shell "su -c 'sh /data/local/tmp/apatch-anland-setup.sh'"
adb reboot
```

The three PowerShell scripts now default to the **recommended APatch image**. A failed preflight or a failed hash verification must stop the process. If you just unlocked the bootloader and have no root yet, `su`-based backup is unavailable — read the [Root guide](docs/getting-started/root-apatch.md) (Chinese) before flashing.

Rollback: `powershell -ExecutionPolicy Bypass -File .\scripts\restore-boot.ps1` (uses the newest `boot_b.img` under `backup/`).

For step-by-step explanations, manual fastboot commands, per-step success criteria and the legacy Magisk route, use the [installation guide](docs/getting-started/install.md) (Chinese; commands are copy-paste ready).

## Documentation map

Most long-form guides are in Chinese; code blocks and commands are universal. This page is the English overview.

| Topic | Document |
|---|---|
| Quick start | [docs/getting-started/quick-start.md](docs/getting-started/quick-start.md) |
| Full installation, verification & rollback | [docs/getting-started/install.md](docs/getting-started/install.md) |
| Unlock, APatch setup and authorization | [docs/getting-started/root-apatch.md](docs/getting-started/root-apatch.md) |
| FAQ | [docs/getting-started/faq.md](docs/getting-started/faq.md) |
| Compatibility matrix | [docs/reference/compatibility.md](docs/reference/compatibility.md) |
| Reproducible build methodology | [docs/reference/build.md](docs/reference/build.md) |
| License, source and redistribution notice | [docs/reference/notice.md](docs/reference/notice.md) |
| Root migration record | [docs/reference/apatch-migration.md](docs/reference/apatch-migration.md) |
| Chrome/VA-API green-screen RCA and fix | [docs/troubleshooting/video-green-screen.md](docs/troubleshooting/video-green-screen.md) |
| Dolphin/Ark context-menu hang RCA and fix | [docs/troubleshooting/ark-context-menu-hang.md](docs/troubleshooting/ark-context-menu-hang.md) |
| Stylus reconnect / suspend-loop RCA | [docs/troubleshooting/pen-suspend.md](docs/troubleshooting/pen-suspend.md) |
| Debug and VA-API methodologies | [docs/README.md](docs/README.md) |

## What changed in v1.1

- Root moved from Magisk to **APatch 11307 + KernelPatch 0.14.0** after KernelSU was abandoned upstream for this non-GKI tree and `ksud` failed to bootstrap on this ROM.
- Added `boot-APatch-4.19.325.img` and `boot-pure-4.19.325.img`.
- Added the APatch setup scripts and a full unlock → APatch → flash guide.
- Kept the v1.0 Magisk image as legacy.
- Separate container-side fixes for Dolphin/Ark context menus and Chrome VA-API video were published on 2026-12-15/16. See [CHANGELOG](CHANGELOG.md).

## Source, license and credits

- Kernel base: [smith-dog/kernel-tb371fc](https://github.com/smith-dog/kernel-tb371fc) at `c3df39c507c11eebb124224bd34e3ab701b6d1f3`, GPL-2.0. Local changes are in [`patches/`](patches/) and [`configs/`](configs/).
- Container runtime: [Droidspaces-OSS](https://github.com/ravindu644/Droidspaces-OSS).
- Root: [APatch 11307](https://github.com/bmax121/APatch/releases/tag/11307) / KernelPatch 0.14.0.
- This is an unofficial community project, not affiliated with Lenovo, Qualcomm, Droidspaces or APatch. See [NOTICE](docs/reference/notice.md) for licensing, third-party ramdisk notes and disclaimers.
- Contributions are welcome — read [CONTRIBUTING](CONTRIBUTING.md); report security issues as described in [SECURITY](SECURITY.md).

---

## Author

**宇轩tech科技** — same name on Bilibili and Douyin

- Bilibili: <https://space.bilibili.com/197907535>
- Douyin: **宇轩tech科技**
- QQ group: **801154677**

Follow, star, open an issue/PR, or join the group.

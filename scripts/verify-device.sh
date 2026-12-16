#!/usr/bin/env bash
# Post-flash verification for TB371FC (run from Windows via WSL or Git Bash with adb in PATH).
# Read-only: never writes to the device.
set -u
say() { printf '\n=== %s ===\n' "$*"; }

say "device presence"
adb devices -l

say "boot completed"
adb shell getprop sys.boot_completed
adb shell getprop ro.boot.slot_suffix
adb shell getprop ro.build.display.id

say "kernel actually running"
adb shell uname -a
adb shell cat /proc/version

say "root (APatch recommended; Magisk legacy)"
adb shell 'su -c "id"' 2>&1
adb shell 'su -c "command -v apd >/dev/null 2>&1 && echo apatch-userspace-present; command -v magisk >/dev/null 2>&1 && magisk -V"' 2>&1

say "SELinux"
adb shell 'su -c getenforce'

say "kernel taint / module errors"
adb shell 'su -c "dmesg | grep -iE \"module|verif|taint|bug:\" | tail -30"'

say "network"
adb shell 'su -c "ip -o addr show | head -10"'
adb shell 'su -c "cat /sys/class/net/wlan0/operstate"'

say "display"
adb shell 'wm size; wm density'
adb shell 'dumpsys SurfaceFlinger | grep -m1 -i "display"' 2>/dev/null

say "input devices"
adb shell 'su -c "ls /dev/input/; getevent -pl 2>/dev/null | grep -E \"add device|name:\" | head -20"'

say "audio"
adb shell 'su -c "ls /sys/module | grep -E \"tfa|wcd|bolero|machine\" "'
adb shell 'dumpsys media.audio_flinger | head -20' 2>/dev/null

say "Droidspaces requirements"
adb shell 'su -c "/data/local/tmp/droidspaces check"' 2>&1

echo
echo "Done."

#!/usr/bin/env bash
# =============================================================================
# build-kernel.sh - reproduce the TB371FC Droidspaces kernel build
#
# Run inside WSL2 Ubuntu (root), e.g.:
#   wsl -d Ubuntu -u root -- bash /mnt/d/tb371fc-droidspaces/scripts/build-kernel.sh
#
# NOTE: This is the original build automation, kept as a reference record.
# It expects the upstream tb371fc/config-v2.2.txt, a local kernel tarball,
# your own boot backup and firmware files, and several /mnt/d/... paths below.
# Adjust ROOT / BASE_BOOT / SRC_TARBALL / FW_SRC to your own layout first.
# The shipping config is configs/config-penoff.txt (variant D); the intermediate
# boot-droidspaces.img and boot-clean.img are experiment variants, not releases.
# For the v1.1 APatch image, build variant D and then embed KernelPatch with
# kptools + stock ramdisk as described in docs/reference/apatch-migration.md.
#
# Prerequisites (once):
#   apt-get install -y build-essential libssl-dev libelf-dev flex bison bc cpio \
#     unzip device-tree-compiler lz4 zstd kmod gcc-aarch64-linux-gnu \
#     binutils-aarch64-linux-gnu clang llvm lld rsync
#
# Inputs
#   SRC_TARBALL  kernel-tb371fc main snapshot (see README for URL + commit)
#   BOOT_BASE    the device's own boot_b backup (Magisk-patched ramdisk + DTB tail)
#   FW_DIR       tfa98xx_QS.cnt + tfa98xx_YC.cnt extracted from the device
#   FW_SRC       optional local directory holding those two .cnt files
#
# Outputs
#   $OUT/Image                 raw arm64 kernel
#   $OUT/boot-base.img         baseline boot image (no config change)
#   $OUT/boot-droidspaces.img  boot image with the Droidspaces option set
# =============================================================================
set -euo pipefail

ROOT=${ROOT:-/root/tb371fc}
SRC=$ROOT/src/smith
OUT=$ROOT/out
FW=$ROOT/fw
FW_SRC=${FW_SRC:-/mnt/d/tb371fc-droidspaces/dl/fw}
BASE_BOOT=${BASE_BOOT:-/mnt/d/tb371fc-droidspaces/backup/20261212-200634-boot_b.img}
SRC_TARBALL=${SRC_TARBALL:-/mnt/d/tb371fc-droidspaces/dl/smith-main.tar.gz}

mkdir -p "$ROOT/src" "$OUT" "$FW" "$ROOT/work"

# --- 1. source tree -----------------------------------------------------------
if [ ! -d "$SRC" ]; then
  tar -xzf "$SRC_TARBALL" -C "$ROOT/src"
  mv "$ROOT/src/kernel-tb371fc-main" "$SRC"
fi

# --- 1b. repair absolute symlinks the tarball carries from the author's box ---
cd "$SRC"
python3 - <<'PY'
import os
root = os.getcwd()
for dp, dns, fns in os.walk(root):
    for n in dns + fns:
        p = os.path.join(dp, n)
        if not os.path.islink(p) or os.path.exists(p):
            continue
        tgt = os.readlink(p)
        k = tgt.find('android_kernel_lenovo_tb371fc/')
        if k < 0:
            continue
        rel = tgt[k + len('android_kernel_lenovo_tb371fc/'):]
        full = os.path.join(root, rel)
        if os.path.exists(full):
            os.remove(p)
            os.symlink(os.path.relpath(full, dp), p)
            print("fixed symlink", os.path.relpath(p, root), "->", rel)
PY

# --- 2. firmware the config embeds -------------------------------------------
# (pull from the device: adb shell su -c 'cp /vendor/firmware/tfa98xx_*.cnt /data/local/tmp/')
cp -n "$FW_SRC/tfa98xx_QS.cnt" "$FW/" 2>/dev/null || true
cp -n "$FW_SRC/tfa98xx_YC.cnt" "$FW/" 2>/dev/null || true

# --- 3. build flags -----------------------------------------------------------
FLAGS=(ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu-
       CC=clang CLANG_TRIPLE=aarch64-linux-gnu- AS=aarch64-linux-gnu-as)
# the vendor tree needs a few clang-21 diagnostics demoted to warnings
KCF="KCFLAGS=-Wno-error -Wno-error=strict-prototypes -Wno-error=implicit-int -Wno-error=incompatible-pointer-types -Wno-error=date-time -include $SRC/drivers/staging/fw-api/fw/p226_compat.h"

build() {  # build <outdir> <config-source>
  local o=$1 cfg=$2
  rm -rf "$o"; mkdir -p "$o"
  cp "$cfg" "$o/.config"
  scripts/config --file "$o/.config" --set-str EXTRA_FIRMWARE_DIR "$FW"
  make -s O="$o" "${FLAGS[@]}" olddefconfig
  make -j"$(nproc)" O="$o" "${FLAGS[@]}" "$KCF" DYNAMIC_SINGLE_CHIP=qca6390 Image
}

cd "$SRC"

# --- 4. baseline --------------------------------------------------------------
build "$OUT/base" tb371fc/config-v2.2.txt
python3 tb371fc/tools/repack_boot.py "$BASE_BOOT" \
    "$OUT/base/arch/arm64/boot/Image" "$OUT/boot-base.img"

# --- 5. adapted (Droidspaces options) ----------------------------------------
rm -rf "$OUT/adapt"; mkdir -p "$OUT/adapt"
cp tb371fc/config-v2.2.txt "$OUT/adapt/.config"
scripts/config --file "$OUT/adapt/.config" \
  -e SYSVIPC -e CGROUP_NET_PRIO \
  -e NF_TABLES -e NF_TABLES_INET \
  -e IP6_NF_NAT -e IP6_NF_TARGET_MASQUERADE -e NETFILTER_XT_TARGET_MASQUERADE
scripts/config --file "$OUT/adapt/.config" --set-str EXTRA_FIRMWARE_DIR "$FW"
make -s O="$OUT/adapt" "${FLAGS[@]}" olddefconfig
make -j"$(nproc)" O="$OUT/adapt" "${FLAGS[@]}" "$KCF" DYNAMIC_SINGLE_CHIP=qca6390 Image

python3 tb371fc/tools/repack_boot.py "$BASE_BOOT" \
    "$OUT/adapt/arch/arm64/boot/Image" "$OUT/boot-droidspaces.img"

# --- 6. variant C: drop the two options AOSP's compatibility matrix forbids ----
# (SYSVIPC / IP6_NF_NAT must be 'n' in compatibility_matrix.5.xml, otherwise the
#  device shows a "There's an internal problem" dialog on every boot)
rm -rf "$OUT/clean"; mkdir -p "$OUT/clean"
cp "$OUT/base/.config" "$OUT/clean/.config"
scripts/config --file "$OUT/clean/.config" \
  -e CGROUP_NET_PRIO -e NF_TABLES -e NF_TABLES_INET \
  -e NETFILTER_XT_TARGET_MASQUERADE \
  -d SYSVIPC -d IP6_NF_NAT -d IP6_NF_TARGET_MASQUERADE
scripts/config --file "$OUT/clean/.config" --set-str EXTRA_FIRMWARE_DIR "$FW"
make -s O="$OUT/clean" "${FLAGS[@]}" olddefconfig
make -j"$(nproc)" O="$OUT/clean" "${FLAGS[@]}" "$KCF" DYNAMIC_SINGLE_CHIP=qca6390 Image
python3 tb371fc/tools/repack_boot.py "$BASE_BOOT" \
    "$OUT/clean/arch/arm64/boot/Image" "$OUT/boot-clean.img"

# --- 7. variant D: also disable the CTN730 stylus WLC driver ------------------
# The reverse-engineered ctn730 state machine loops on this device and its event
# storm prevents suspend; the stylus *drawing* path (NVT touch) is unaffected.
cat > drivers/misc/ctn730_stub.c <<'EOF'
// SPDX-License-Identifier: GPL-2.0-only
/* Stubs used when CONFIG_NFC_NXP_CTN730=n (see docs/troubleshooting/pen-suspend.md). */
#include <linux/module.h>
#include <linux/notifier.h>

int check_tp_state(unsigned long enable)
{
	(void)enable;
	return 1;
}
EXPORT_SYMBOL(check_tp_state);

int ctn730_notifier_register(struct notifier_block *nb)
{
	(void)nb;
	return 0;
}
EXPORT_SYMBOL(ctn730_notifier_register);

int ctn730_notifier_unregister(struct notifier_block *nb)
{
	(void)nb;
	return 0;
}
EXPORT_SYMBOL(ctn730_notifier_unregister);

int is_stylus_attached(void)
{
	return 0;
}
EXPORT_SYMBOL(is_stylus_attached);
EOF
python3 - <<'PY'
p = 'drivers/misc/Makefile'
s = open(p).read()
if 'ctn730_stub.o' not in s:
    s = s.replace('obj-$(CONFIG_NFC_NXP_CTN730)\t+=ctn730/',
                  'obj-$(CONFIG_NFC_NXP_CTN730)\t+=ctn730/\n'
                  'ifeq ($(CONFIG_NFC_NXP_CTN730),)\nobj-y\t+= ctn730_stub.o\nendif')
    open(p, 'w').write(s)
PY

rm -rf "$OUT/penoff"; mkdir -p "$OUT/penoff"
cp "$OUT/clean/.config" "$OUT/penoff/.config"
scripts/config --file "$OUT/penoff/.config" -d NFC_NXP_CTN730
scripts/config --file "$OUT/penoff/.config" --set-str EXTRA_FIRMWARE_DIR "$FW"
make -s O="$OUT/penoff" "${FLAGS[@]}" olddefconfig
make -j"$(nproc)" O="$OUT/penoff" "${FLAGS[@]}" "$KCF" DYNAMIC_SINGLE_CHIP=qca6390 Image
python3 tb371fc/tools/repack_boot.py "$BASE_BOOT" \
    "$OUT/penoff/arch/arm64/boot/Image" "$OUT/boot-nopen.img"

echo
echo "built:"
ls -l "$OUT"/boot-*.img
sha256sum "$OUT"/boot-*.img

#!/usr/bin/env bash
# TB371FC: apply the local DroidSpaces Media Decode 0.5.1 VA-API NV12 geometry
# fix (Kona 4.19 64-bit uses 512-byte stride and scanline alignment).
#
# Run INSIDE the Debian container as root.  Requires build tools and headers:
#   apt-get install -y build-essential pkg-config libva-dev libdrm-dev curl patch
#
# Usage:
#   bash tb371fc-fix-vaapi-stride.sh status
#   bash tb371fc-fix-vaapi-stride.sh apply [--src-dir <droidspaces-media-decode>]
#   bash tb371fc-fix-vaapi-stride.sh revert
#
# apply downloads DroidSpaces Media Decode at commit d6b16e56 (0.5.1), applies
# patches/vaapi-kona-512-stride-slice.patch, builds msm_drm_drv_video.so, backs
# up the original driver and installs the rebuilt one.
#
# It only acts on the exact known original or a build SHA recorded by a prior
# apply; any other version/package is refused rather than silently patched.
# Browser processes which already loaded the old .so must be restarted (at
# least Chrome's GPU process) for the new library to take effect.

set -u
SCRIPT_DIR=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
PATCH="${PATCH:-$SCRIPT_DIR/../patches/vaapi-kona-512-stride-slice.patch}"
DRIVER="${DRIVER:-/usr/lib/aarch64-linux-gnu/dri/msm_drm_drv_video.so}"
BACKUP="${BACKUP:-/var/lib/tb371fc-fixes/msm_drm_drv_video.so.0.5.1.orig}"
ORIG_SHA256=5440142c9581af9505450d7d21db83d5c49c27ebe54a162d6064911774c83127
# SHA of our first local build. A rebuild at another path changes DWARF and
# therefore the SHA; apply records the resulting build SHA in $STATE instead.
FIXED_SHA256=faad7f0307b103b1a9a3d58c7df52dcdd6cbec8c6cea98c156400de876db21d9
SRC_COMMIT=d6b16e56b078d457a304fef08e6e59968a6acbd4
SRC_URL="https://codeload.github.com/Re-s/droidspaces-media-decode/tar.gz/$SRC_COMMIT"

usage() {
  sed -n '2,/^$/p' "$0" | sed 's/^# \{0,1\}//'
  exit "${1:-0}"
}

die() { echo "ERROR: $*" >&2; exit 1; }
sha() { sha256sum -- "$1" | awk '{print $1}'; }

[ $# -gt 0 ] || set -- status
case "$1" in
  status|apply|revert) CMD=$1; shift ;;
  -h|--help|help) usage 0 ;;
  *) echo "unknown command: $1" >&2; usage 2 ;;
esac

SRC_DIR=""
while [ $# -gt 0 ]; do
  case "$1" in
    --src-dir)
      [ $# -ge 2 ] || die "--src-dir needs a path"
      SRC_DIR=$2; shift 2 ;;
    --driver)
      [ $# -ge 2 ] || die "--driver needs a path"
      DRIVER=$2; shift 2 ;;
    --backup)
      [ $# -ge 2 ] || die "--backup needs a path"
      BACKUP=$2; shift 2 ;;
    -h|--help) usage 0 ;;
    *) die "unknown option: $1" ;;
  esac
done

[ -f "$DRIVER" ] || die "VA driver not found: $DRIVER"
CUR=$(sha "$DRIVER")
STATE="${STATE:-$(dirname -- "$BACKUP")/vaapi-stride.sha}"
RECORDED_SHA=""
[ -f "$STATE" ] && RECORDED_SHA=$(cat "$STATE" 2>/dev/null || true)

case "$CMD" in
  status)
    echo "driver : $DRIVER"
    echo "sha256 : $CUR"
    if [ "$CUR" = "$ORIG_SHA256" ]; then
      echo "state  : original 0.5.1 (assumes 128/32 alignment; broken on TB371FC)"
    elif [ "$CUR" = "$FIXED_SHA256" ] || { [ -n "$RECORDED_SHA" ] && [ "$CUR" = "$RECORDED_SHA" ]; }; then
      echo "state  : patched (local 512-align build)"
    else
      echo "state  : unknown build (script will refuse to change it)"
    fi
    if [ -f "$BACKUP" ]; then
      echo "backup : $BACKUP ($(sha "$BACKUP"))"
    else
      echo "backup : $BACKUP (missing)"
    fi
    ;;

  apply)
    if [ "$CUR" = "$FIXED_SHA256" ] || { [ -n "$RECORDED_SHA" ] && [ "$CUR" = "$RECORDED_SHA" ]; }; then
      echo "Already patched: $DRIVER"
      echo "Restart Chrome (or its GPU process) if the old library is still loaded."
      exit 0
    fi
    [ "$CUR" = "$ORIG_SHA256" ] || die "refusing: driver SHA $CUR is neither the known original nor a build recorded by this script"

    for t in make cc pkg-config patch tar curl sha256sum; do
      command -v "$t" >/dev/null 2>&1 || die "missing tool: $t (apt-get install build-essential pkg-config libva-dev libdrm-dev curl patch)"
    done
    pkg-config --exists libva  || die "missing libva headers (apt-get install libva-dev)"
    pkg-config --exists libdrm || die "missing libdrm headers (apt-get install libdrm-dev)"
    [ -f "$PATCH" ] || die "patch not found: $PATCH"

    WORK=""
    cleanup() { [ -n "$WORK" ] && rm -rf -- "$WORK"; }
    trap cleanup EXIT

    if [ -z "$SRC_DIR" ]; then
      WORK=$(mktemp -d /tmp/tb371fc-dmd-src.XXXXXX) || exit 1
      echo "Downloading DroidSpaces Media Decode $SRC_COMMIT ..."
      curl -fsSL --retry 3 --connect-timeout 20 --max-time 180 "$SRC_URL" -o "$WORK/src.tar.gz" \
        || die "download failed; pass --src-dir <source tree> instead"
      tar -xzf "$WORK/src.tar.gz" -C "$WORK" || die "tar failed"
      SRC_DIR=$(find "$WORK" -mindepth 1 -maxdepth 1 -type d | head -n1)
    fi
    [ -f "$SRC_DIR/vaapi-driver/src/v4l2_backend.c" ] || die "not a droidspaces-media-decode source tree: $SRC_DIR"

    if grep -q 'int want_stride = (d->w + 511) & ~511' "$SRC_DIR/vaapi-driver/src/v4l2_backend.c"; then
      echo "Source tree already carries the 512-alignment patch."
    else
      (cd "$SRC_DIR" && patch -p1 --forward --batch < "$PATCH") || die "patch did not apply cleanly"
    fi

    echo "Building ..."
    make -C "$SRC_DIR/vaapi-driver" clean >/dev/null 2>&1 || true
    make -C "$SRC_DIR/vaapi-driver" -j"$(nproc)" || die "build failed"
    BUILT="$SRC_DIR/vaapi-driver/build/msm_drm_drv_video.so"
    [ -f "$BUILT" ] || die "build produced no $BUILT"

    install -d -m 0755 "$(dirname -- "$BACKUP")" || die "cannot create backup directory"
    cp -p -- "$DRIVER" "$BACKUP" || die "cannot back up driver"
    chmod 0644 -- "$BACKUP" 2>/dev/null || true
    [ "$(sha "$BACKUP")" = "$ORIG_SHA256" ] || die "backup SHA mismatch; refusing to continue"

    install -m 0644 -- "$BUILT" "$DRIVER" || die "install failed"
    NEW=$(sha "$DRIVER")
    echo "Installed $DRIVER"
    echo "  before: $ORIG_SHA256"
    echo "  after : $NEW"
    [ "$NEW" != "$ORIG_SHA256" ] || die "installed file is still the original!"
    printf '%s\n' "$NEW" > "$STATE" || die "cannot record installed SHA in $STATE"
    echo "Done. Back up is at $BACKUP"
    echo "Recorded installed SHA in $STATE"
    echo "Next: restart Chrome/GPU process, then run: bash $SCRIPT_DIR/video-vaapi-selftest.sh"
    ;;

  revert)
    if [ ! -f "$BACKUP" ]; then
      # Also accept the backup name used during the 2026-12-16 local repair.
      for cand in "$DRIVER.orig-0.5.1" "$(dirname -- "$DRIVER")/msm_drm_drv_video.so.orig-0.5.1"; do
        if [ -f "$cand" ]; then BACKUP=$cand; break; fi
      done
    fi
    [ -f "$BACKUP" ] || die "no backup found (looked for $BACKUP and $DRIVER.orig-0.5.1)"
    [ "$(sha "$BACKUP")" = "$ORIG_SHA256" ] || die "backup SHA mismatch: refusing to restore $BACKUP"
    install -m 0644 -- "$BACKUP" "$DRIVER" || die "restore failed"
    rm -f -- "$STATE" 2>/dev/null || true
    echo "Restored original driver: $(sha "$DRIVER")"
    echo "Restart Chrome/GPU process to unload the patched library."
    ;;
esac

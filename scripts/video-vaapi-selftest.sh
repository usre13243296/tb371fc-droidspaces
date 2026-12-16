#!/usr/bin/env bash
# TB371FC VA-API decode self-test. Run INSIDE the Debian container.
#
# It generates short testsrc2 streams (H.264 matrix + HEVC/VP9 720p), decodes
# them twice through FFmpeg -- software and VA-API hardware -- and compares the
# MD5 of the raw yuv420p output. Byte-identical output is the pass criterion.
# It also prints the CAPTURE geometry the DroidSpaces msm_drm VA driver used.
#
# Requirements inside the container: ffmpeg, vainfo (optional display),
# libva/libdrm, DroidSpaces Media Decode VA driver, /dev/video32 and
# /dev/dri/renderD128. The user must be in the droidspaces-gpu group, or root.
#
# Usage: bash video-vaapi-selftest.sh [--quick] [--no-extra-codecs]
#        --quick            only 1280x720 H.264
#        --no-extra-codecs  skip the HEVC / VP9 720p cases
# Exit: 0 all PASS, 1 any FAIL, 2 environment error.
#
# On the unpatched DroidSpaces 0.5.1 driver for TB371FC the first 720p case
# fails: the VA driver assumes 128-byte stride / 32-line slices while this
# 64-bit Kona kernel's NV12 geometry is 512-aligned. See
# VIDEO-VAAPI-METHODOLOGY.md and INCIDENT-video-green-screen.md.

set -u
export LIBVA_DRIVER_NAME="${LIBVA_DRIVER_NAME:-msm_drm}"
export LIBVA_DRIVERS_PATH="${LIBVA_DRIVERS_PATH:-/usr/lib/aarch64-linux-gnu/dri}"
export DMD_VA_LOG="${DMD_VA_LOG:-1}"

QUICK=0
EXTRA_CODECS=1
for a in "$@"; do
  case "$a" in
    --quick) QUICK=1 ;;
    --no-extra-codecs) EXTRA_CODECS=0 ;;
    -h|--help) sed -n '2,21p' "$0"; exit 0 ;;
    *) echo "unknown option: $a" >&2; exit 2 ;;
  esac
done

for c in ffmpeg timeout sha256sum; do
  command -v "$c" >/dev/null 2>&1 || { echo "missing tool: $c" >&2; exit 2; }
done
[ -e /dev/video32 ] || { echo "missing /dev/video32" >&2; exit 2; }
[ -e /dev/dri/renderD128 ] || { echo "missing /dev/dri/renderD128" >&2; exit 2; }

TMP=$(mktemp -d /tmp/tb371fc-vaapi-selftest.XXXXXX) || exit 2
trap 'rm -rf "$TMP"' EXIT
PASS=0; FAIL=0; SKIP=0

echo "== environment =="
uname -a
if command -v vainfo >/dev/null 2>&1; then
  vainfo 2>/dev/null | grep -m1 'Driver version' || echo "vainfo: no driver version"
else
  echo "vainfo not installed (optional)"
fi
echo "LIBVA_DRIVER_NAME=$LIBVA_DRIVER_NAME"
echo "LIBVA_DRIVERS_PATH=$LIBVA_DRIVERS_PATH"
echo

# ---------------------------------------------------------------------------
# helpers
# ---------------------------------------------------------------------------
gen_h264() { # w h out
  timeout 120 ffmpeg -nostdin -hide_banner -loglevel error -y \
    -f lavfi -i "testsrc2=size=${1}x${2}:rate=30" -t 1 \
    -c:v libx264 -preset ultrafast -pix_fmt yuv420p -g 60 -bf 0 "$3"
}
gen_hevc() {
  timeout 120 ffmpeg -nostdin -hide_banner -loglevel error -y \
    -f lavfi -i "testsrc2=size=${1}x${2}:rate=30" -t 1 \
    -c:v libx265 -preset ultrafast -x265-params log-level=error \
    -pix_fmt yuv420p -g 60 -bf 0 -tag:v hvc1 "$3"
}
gen_vp9() {
  timeout 120 ffmpeg -nostdin -hide_banner -loglevel error -y \
    -f lavfi -i "testsrc2=size=${1}x${2}:rate=30" -t 1 \
    -c:v libvpx-vp9 -deadline realtime -cpu-used 5 -b:v 2M -g 60 -bf 0 "$3"
}

# run_sw <src> : echo MD5 or nothing
run_sw() {
  timeout 60 ffmpeg -nostdin -hide_banner -loglevel error -i "$1" \
    -pix_fmt yuv420p -f md5 - 2>/dev/null | tr -d '\r\n' | sed -n 's/.*MD5=\([0-9a-f]\{32\}\).*/\1/p'
}

# run_hw <src> <errfile> : echo MD5 or nothing
run_hw() {
  timeout 60 ffmpeg -nostdin -hide_banner -loglevel error \
    -vaapi_device /dev/dri/renderD128 -hwaccel vaapi \
    -hwaccel_output_format vaapi -i "$1" \
    -vf 'hwdownload,format=nv12' -pix_fmt yuv420p -f md5 - \
    2>"$2" | tr -d '\r\n' | sed -n 's/.*MD5=\([0-9a-f]\{32\}\).*/\1/p'
}

check_case() { # label src generator-ok
  local label="$1" src="$2" gen_rc="$3"
  local err="$TMP/err.txt"
  local sw hw geom rc
  if [ "$gen_rc" -ne 0 ] || [ ! -s "$src" ]; then
    printf '[FAIL] %-24s generation failed (rc=%s)\n' "$label" "$gen_rc"
    FAIL=$((FAIL+1)); return
  fi
  sw=$(run_sw "$src")
  hw=$(run_hw "$src" "$err")
  geom=$(grep -aE '\[v4l2\] CAPTURE 就绪:' "$err" | tail -n1 | sed 's/.*CAPTURE 就绪: //')
  if [ -z "$sw" ] || [ -z "$hw" ]; then
    printf '[FAIL] %-24s sw=%s hw=%s\n' "$label" "${sw:-<none>}" "${hw:-<none>}"
    grep -aE 'msm_vidc|\[v4l2\]|\[dmd-va\]|Error|error' "$err" | tail -n 12
    FAIL=$((FAIL+1)); return
  fi
  if [ "$sw" = "$hw" ]; then
    printf '[PASS] %-24s md5=%s\n' "$label" "$sw"
    [ -n "$geom" ] && printf '       geometry: %s\n' "$geom"
    PASS=$((PASS+1))
  else
    printf '[FAIL] %-24s sw=%s hw=%s\n' "$label" "$sw" "$hw"
    [ -n "$geom" ] && printf '       geometry: %s\n' "$geom"
    FAIL=$((FAIL+1))
  fi
}

# ---------------------------------------------------------------------------
# H.264 resolution matrix (includes 1080p, non-128 widths, and 4K)
# ---------------------------------------------------------------------------
if [ "$QUICK" = 1 ]; then
  SIZES="1280x720"
else
  SIZES="1280x720 1024x576 1536x864 1920x1080 856x480 864x480 3840x2160"
fi

for spec in $SIZES; do
  w=${spec%x*}; h=${spec#*x}
  src="$TMP/h264-${w}x${h}.mp4"
  gen_h264 "$w" "$h" "$src"; rc=$?
  check_case "H.264 ${w}x${h}" "$src" "$rc"
  rm -f "$src"
done

# ---------------------------------------------------------------------------
# codec coverage at 720p (HEVC / VP9); skip only if the encoder is missing
# ---------------------------------------------------------------------------
if [ "$EXTRA_CODECS" = 1 ] && [ "$QUICK" = 0 ]; then
  for c in hevc vp9; do
    if [ "$c" = hevc ]; then
      if ! ffmpeg -hide_banner -encoders 2>/dev/null | grep -q ' libx265 '; then
        echo "[SKIP] HEVC 720p (libx265 encoder not available)"; SKIP=$((SKIP+1)); continue
      fi
      src="$TMP/hevc-720.mp4"; gen_hevc 1280 720 "$src"; rc=$?
      check_case "HEVC 1280x720" "$src" "$rc"
    else
      if ! ffmpeg -hide_banner -encoders 2>/dev/null | grep -q ' libvpx-vp9 '; then
        echo "[SKIP] VP9 720p (libvpx-vp9 encoder not available)"; SKIP=$((SKIP+1)); continue
      fi
      src="$TMP/vp9-720.mp4"; gen_vp9 1280 720 "$src"; rc=$?
      check_case "VP9 1280x720" "$src" "$rc"
    fi
    rm -f "$src"
  done
fi

echo
echo "RESULT: PASS=$PASS FAIL=$FAIL SKIP=$SKIP"
if [ "$FAIL" -ne 0 ]; then
  echo "HINT: compare the geometry line above with the driver's sizeimage."
  echo "      On Kona 4.19 NV12: stride=align(w,512), slice_h=align(h,512)."
  exit 1
fi
exit 0

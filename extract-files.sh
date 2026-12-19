#!/usr/bin/env bash
#
# extract-files.sh - populate vendor/lava/lxx521/proprietary from a stock dump.
#
# The blobs cannot be pulled from a booted phone: /vendor is 0600/0700 on the
# stock user build (cat /vendor/build.prop -> Permission denied) and adb pull
# only ever sees the shell user. So the source is an unpacked firmware image:
#
#   tools/build_stock_dump.sh --firmware ~/lxx521-stock --out ~/lxx521-dump
#   ./extract-files.sh -s ~/lxx521-dump
#   ./extract-files.sh -s ~/lxx521-dump --check        # verify only
#
# The dump directory must contain the vendor partition root, i.e.
# <dump>/vendor/lib64/libmtkcam_hal_core.so and friends.
#
set -euo pipefail

VENDOR_PATH="vendor/lava/lxx521"
PROPRIETARY="${VENDOR_PATH}/proprietary"
MANIFEST="device/lava/lxx521/proprietary-files.txt"

SRC=""
MODE="extract"

usage() {
    cat <<EOF
usage: $0 -s <stock-dump-dir> [--clean] [--check]

  -s, --src DIR   directory holding the unpacked stock partitions
                  (must contain vendor/, e.g. <dump>/vendor/lib64/...)
  --clean         remove ${PROPRIETARY} before extracting
  --check         verify the tree against proprietary-files.txt, copy nothing
  -h, --help      this text

The manifest lists 2863 blobs. Extraction writes them under
${PROPRIETARY}/ with the stock path preserved, then regenerates
${VENDOR_PATH}/lxx521-vendor.mk and ${VENDOR_PATH}/Android.bp.
EOF
}

while [ $# -gt 0 ]; do
    case "$1" in
        -s|--src)   [ -n "${2:-}" ] || { echo "extract-files: -s requires a directory argument" >&2; exit 2; }; SRC="$2"; shift 2 ;;
        --clean)    MODE="clean"; shift ;;
        --check)    MODE="check"; shift ;;
        -h|--help)  usage; exit 0 ;;
        *)          echo "extract-files: unknown argument: $1" >&2; usage >&2; exit 2 ;;
    esac
done

# ------------------------------------------------------------------ build root
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
if [ -n "${ANDROID_BUILD_TOP:-}" ] && [ -d "${ANDROID_BUILD_TOP}/device/lava/lxx521" ]; then
    ROOT="${ANDROID_BUILD_TOP}"
else
    ROOT="$(cd "${SCRIPT_DIR}/../../.." && pwd)"
    if [ ! -d "${ROOT}/build/make" ] && [ ! -d "${ROOT}/device" ]; then
        echo "extract-files: ${ROOT} does not look like an Android build root." >&2
        echo "               Set ANDROID_BUILD_TOP to the checkout root." >&2
        exit 2
    fi
fi
cd "$ROOT"

if [ ! -f "$MANIFEST" ]; then
    echo "extract-files: ${MANIFEST} not found; run this from the device tree" >&2
    exit 2
fi

PYTHON=""
for candidate in python3 python; do
    if command -v "$candidate" >/dev/null 2>&1; then PYTHON="$candidate"; break; fi
done

if [ "$MODE" = "check" ]; then
    [ -n "$PYTHON" ] || { echo "extract-files: python3 is required for --check" >&2; exit 2; }
    exec "$PYTHON" device/lava/lxx521/tools/gen_vendor_makefiles.py --check
fi

if [ -z "$SRC" ]; then
    echo "extract-files: -s <stock-dump-dir> is required (see --help)" >&2
    exit 2
fi
if [ ! -d "$SRC" ]; then
    echo "extract-files: ${SRC} is not a directory" >&2
    exit 2
fi
if [ ! -d "$SRC/vendor" ]; then
    echo "extract-files: ${SRC}/vendor does not exist - point -s at a dump that" >&2
    echo "               contains the vendor partition root (tools/build_stock_dump.sh)" >&2
    exit 2
fi

if [ "$MODE" = "clean" ]; then
    echo "removing ${PROPRIETARY}"
    rm -rf "$PROPRIETARY"
fi

# ------------------------------------------------------------------- extract
total=0
copied=0
missing_list=""

while IFS= read -r entry || [ -n "$entry" ]; do
    case "$entry" in
        ''|'#'*) continue ;;
    esac
    total=$((total + 1))

    src="${SRC}/${entry}"
    dst="${PROPRIETARY}/${entry}"

    if [ ! -e "$src" ]; then
        missing_list="${missing_list}${entry}"$'\n'
        continue
    fi

    mkdir -p "$(dirname "$dst")"
    # -L matters: several vendor/bin names are symlinks to toybox/toolbox or to
    # the per-platform subdir (camsys_dump_tool -> mt6878/camsys_dump_tool).
    # They are materialised as real files because copy rules cannot make links.
    cp -fL "$src" "$dst"

    case "$entry" in
        vendor/bin/*) chmod 0755 "$dst" ;;
        *)            chmod 0644 "$dst" ;;
    esac
    copied=$((copied + 1))
done < "$MANIFEST"

echo "extract-files: ${copied}/${total} blobs copied from ${SRC}"

if [ -n "$missing_list" ]; then
    count="$(printf '%s' "$missing_list" | grep -c . || true)"
    echo "extract-files: ${count} blobs are absent from the dump:" >&2
    printf '%s' "$missing_list" | head -20 | sed 's/^/  /' >&2
    if [ "$count" -gt 20 ]; then
        echo "  ... and $((count - 20)) more" >&2
    fi
    # Firmware files under vendor/firmware are frequently dropped by OEM dumps;
    # they are needed for Wi-Fi/BT/GNSS at runtime, so this is fatal.
    exit 1
fi

# ------------------------------------------------------------------ makefiles
if [ -n "$PYTHON" ]; then
    "$PYTHON" device/lava/lxx521/tools/gen_vendor_makefiles.py
else
    echo "extract-files: python3 not found, skipping makefile generation." >&2
    echo "               run: python3 device/lava/lxx521/tools/gen_vendor_makefiles.py" >&2
fi

echo "extract-files: done"

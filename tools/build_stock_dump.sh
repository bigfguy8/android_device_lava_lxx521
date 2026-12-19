#!/usr/bin/env bash
#
# build_stock_dump.sh - turn a stock LXX521 firmware dump into the directory
# that extract-files.sh expects.
#
# Input can be either
#   * a firmware folder containing super.img (sparse or raw) and/or the
#     individual vendor.img / odm.img / vendor_dlkm.img / odm_dlkm.img, or
#   * a single super.img passed with --super.
#
# Output layout (--out DIR):
#   DIR/vendor/...          blob root for extract-files.sh
#   DIR/odm/...
#   DIR/vendor_dlkm/...
#   DIR/odm_dlkm/...
#   DIR/_images/*.img       the raw logical images, kept for reference
#   DIR/_bootimages/*.img   boot / init_boot / vendor_boot / dtbo, if present
#
# Tools used, in order of preference per filesystem:
#   erofs  -> fsck.erofs --extract=DIR (erofs-utils >= 1.6)
#   ext4   -> debugfs -R "rdump / DIR"   (e2fsprogs)
#   f2fs   -> fsck.f2fs is not an extractor; use debugfs-style mount if root
# Sparse images are converted with simg2img; super is split with lpunpack.
#
# lpunpack ships in AOSP (system/extras/partition_tools) and in otatools.zip.
#
set -euo pipefail

FW=""
SUPER=""
OUT=""
ALL=0

usage() {
    cat <<'EOF'
usage: build_stock_dump.sh (--firmware DIR | --super FILE) --out DIR [--all]

  --firmware DIR   folder holding super.img and/or vendor.img, odm.img, ...
  --super FILE     a single super.img (sparse or raw)
  --out DIR        destination dump directory
  --all            also unpack system, system_ext and product
  -h, --help       this text

Needs: simg2img (optional), lpunpack, fsck.erofs (erofs-utils) or debugfs
(e2fsprogs). On Debian/Ubuntu:  apt install android-sdk-libsparse-utils
erofs-utils e2fsprogs
EOF
}

while [ $# -gt 0 ]; do
    case "$1" in
        --firmware) [ -n "${2:-}" ] || { echo "build_stock_dump: --firmware requires a directory argument" >&2; exit 2; }; FW="$2"; shift 2 ;;
        --super)    [ -n "${2:-}" ] || { echo "build_stock_dump: --super requires an image file argument" >&2; exit 2; }; SUPER="$2"; shift 2 ;;
        --out)      [ -n "${2:-}" ] || { echo "build_stock_dump: --out requires a directory argument" >&2; exit 2; }; OUT="$2"; shift 2 ;;
        --all)      ALL=1; shift ;;
        -h|--help)  usage; exit 0 ;;
        *)          echo "build_stock_dump: unknown argument: $1" >&2; usage >&2; exit 2 ;;
    esac
done

[ -n "$OUT" ] || { echo "build_stock_dump: --out is required" >&2; exit 2; }
[ -n "$FW" ] || [ -n "$SUPER" ] || { echo "build_stock_dump: --firmware or --super is required" >&2; exit 2; }

need() {
    command -v "$1" >/dev/null 2>&1 || { echo "build_stock_dump: missing tool: $1" >&2; return 1; }
}

mkdir -p "$OUT/_images" "$OUT/_bootimages"

# ------------------------------------------------------------------ locate super
if [ -z "$SUPER" ] && [ -n "$FW" ]; then
    for candidate in "$FW/super.img" "$FW/super_a.img" "$FW/SUPER.img"; do
        if [ -f "$candidate" ]; then SUPER="$candidate"; break; fi
    done
fi

# --------------------------------------------------------------- unsparse helper
unsparse() {   # $1 src  $2 dst
    local src="$1" dst="$2"
    if [ "$(head -c 4 "$src" | od -An -tx1 | tr -d ' \n')" = "3aff26ed" ]; then
        if need simg2img; then
            echo "  simg2img $(basename "$src")"
            simg2img "$src" "$dst"
        else
            echo "build_stock_dump: $src is a sparse image and simg2img is missing" >&2
            exit 1
        fi
    else
        cp -f "$src" "$dst"
    fi
}

# ---------------------------------------------------------------- extract one fs
extract_image() {   # $1 image  $2 partition name
    local img="$1" part="$2" magic
    magic="$(head -c 4 "$img" | od -An -tx1 | tr -d ' \n')"
    rm -rf "$OUT/$part"
    mkdir -p "$OUT/$part"

    case "$magic" in
        e2e1f5e0)   # erofs superblock magic 0xE0F5E1E2, little endian on disk
            if need fsck.erofs; then
                echo "  erofs  -> $OUT/$part"
                fsck.erofs --extract="$OUT/$part" "$img" >/dev/null
            else
                echo "build_stock_dump: fsck.erofs missing (apt install erofs-utils)" >&2
                exit 1
            fi
            ;;
        *)
            # ext4 has its magic at offset 0x438, so probe there.
            local ext4magic
            ext4magic="$(dd if="$img" bs=1 skip=$((0x438)) count=2 status=none 2>/dev/null \
                         | od -An -tx1 | tr -d ' \n' || true)"
            if [ "$ext4magic" = "53ef" ]; then
                if need debugfs; then
                    echo "  ext4   -> $OUT/$part"
                    debugfs -R "rdump / $OUT/$part" "$img" >/dev/null 2>&1
                else
                    echo "build_stock_dump: debugfs missing (apt install e2fsprogs)" >&2
                    exit 1
                fi
            else
                echo "build_stock_dump: $img has unknown filesystem (magic $magic)" >&2
                exit 1
            fi
            ;;
    esac

    if [ "$(cd "$(dirname "$img")" && pwd)/$(basename "$img")" = \
         "$(cd "$OUT/_images" && pwd)/$(basename "$img")" ]; then
        :   # already the reference copy, nothing to do
    else
        cp -f "$img" "$OUT/_images/$part.img"
    fi
}

echo "== stock dump -> $OUT"

PARTS="vendor odm vendor_dlkm odm_dlkm"
if [ "$ALL" -eq 1 ]; then
    PARTS="system system_ext product $PARTS"
fi

# ------------------------------------------------------------------ split super
if [ -n "$SUPER" ] && [ -f "$SUPER" ]; then
    need lpunpack || {
        echo "build_stock_dump: lpunpack is required to split super.img." >&2
        echo "  build it from system/extras/partition_tools, or use otatools.zip" >&2
        exit 1
    }
    echo "-- super: $SUPER"
    unsparse "$SUPER" "$OUT/_images/super.raw.img"
    for part in $PARTS; do
        echo "  lpunpack $part"
        # Do not swallow stderr: a truncated super or an unsupported lpunpack
        # flag looks identical to "partition absent" once the message is gone,
        # and the empty dump only surfaces three steps later in extract-files.
        if ! lpunpack --partition="$part" "$OUT/_images/super.raw.img" "$OUT/_images" \
                2>"$OUT/_images/.lpunpack-$part.err"; then
            echo "  (lpunpack $part failed - the super may not carry it; tool said:)"
            head -5 "$OUT/_images/.lpunpack-$part.err" | sed 's/^/    /'
        fi
        rm -f "$OUT/_images/.lpunpack-$part.err"
    done
fi

# ------------------------------------------------- individual images fallback
for part in $PARTS; do
    if [ -f "$OUT/_images/$part.img" ]; then
        extract_image "$OUT/_images/$part.img" "$part"
        continue
    fi
    found=""
    for candidate in "$FW/$part.img" "$FW/${part}_a.img" "$FW/${part}_b.img"; do
        if [ -n "$FW" ] && [ -f "$candidate" ]; then found="$candidate"; break; fi
    done
    if [ -n "$found" ]; then
        echo "-- $part: $found"
        unsparse "$found" "$OUT/_images/$part.img"
        extract_image "$OUT/_images/$part.img" "$part"
    fi
done

# ------------------------------------------------------------- boot images
for name in boot init_boot vendor_boot dtbo; do
    for candidate in "$FW/$name.img" "$FW/${name}_a.img"; do
        if [ -n "$FW" ] && [ -f "$candidate" ]; then
            cp -f "$candidate" "$OUT/_bootimages/$name.img"
            echo "-- boot image: $name.img"
            break
        fi
    done
done

echo
echo "dump ready: $OUT"
if [ -d "$OUT/vendor" ]; then
    echo "next:  ./extract-files.sh -s $OUT"
else
    echo "warning: $OUT/vendor is empty - extraction will fail" >&2
fi
if [ -f "$OUT/_bootimages/boot.img" ]; then
    echo "kernel: device/lava/lxx521/tools/bootimg_header.py --image $OUT/_bootimages/boot.img \\"
    echo "          --extract device/lava/lxx521/kernel/prebuilt \\"
    echo "          --out device/lava/lxx521/board/kernel_cmdline.txt"
fi

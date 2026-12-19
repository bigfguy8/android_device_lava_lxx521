#!/usr/bin/env python3
"""
gpt_sizes.py - generate board/partition_sizes.mk for lxx521 from a GPT dump.

The partition sizes this device tree needs live only in the GPT. They cannot be
read from the running ROM: /proc/partitions, /sys/class/block/*/size and
/dev/block/by-name/* are all SELinux-denied to the shell user, so the only
sources are the on-disk GPT or a tool that already speaks to the boot ROM.

Accepted inputs
---------------
  --printgpt FILE     output of `mtk printgpt` (mtkclient / mtk r ... / any of
                      the "Offset: 0x.. , Length: 0x.." or two-column hex tables)
  --scatter FILE      SP Flash Tool scatter file (partition_name / partition_size)
  --gpt FILE          raw GPT image or a full disk dump (512 or 4096 byte sectors)
  --list              print every partition and exit

Output (default board/partition_sizes.mk)
----------------------------------------
  BOARD_SUPER_PARTITION_SIZE
  BOARD_LXX521_DYNAMIC_SIZE           (group limit; defaults to the whole super)
  BOARD_BOOTIMAGE_PARTITION_SIZE
  BOARD_INIT_BOOT_IMAGE_PARTITION_SIZE
  BOARD_VENDOR_BOOTIMAGE_PARTITION_SIZE
  BOARD_DTBOIMG_PARTITION_SIZE
  BOARD_METADATAIMAGE_PARTITION_SIZE

Exit codes: 0 ok, 1 unparsable input / missing partition, 2 usage.

Requires: python 3.8+, no third-party modules.
"""

import argparse
import datetime
import os
import re
import struct
import sys

SECTOR = 512
GPT_SIG = b"EFI PART"


# --------------------------------------------------------------------------- #
# parsers
# --------------------------------------------------------------------------- #

class ParseError(Exception):
    pass


def _clean_name(name):
    name = name.strip().strip('"').strip("'")
    name = name.rstrip(":")
    return name


def parse_printgpt(text):
    """
    Pull (name, offset, size) out of mtkclient-style GPT dumps.

    Handles the three shapes that show up in the wild:

        boot_a: Offset: 0x0000000000800000, Length: 0x0000000004000000, Flags: 0x0
        boot_a   0x0000000000800000   0x0000000004000000
        | boot_a | 0x0000000000800000 | 0x0000000004000000 |

    Offset is accepted but not required; the size is what the build needs.
    """
    parts = {}
    pat_offset_first = re.compile(
        r"^\s*\|?\s*([A-Za-z0-9_.\-]+)\s*\|?\s*[: ]\s*"
        r"(?:Offset|offset|Start|start)\s*[:=]?\s*(0x[0-9a-fA-F]+)\s*,?\s*"
        r"(?:Length|length|Size|size)\s*[:=]?\s*(0x[0-9a-fA-F]+)",
        re.MULTILINE,
    )
    pat_table = re.compile(
        r"^\s*\|?\s*([A-Za-z0-9_.\-]+)\s*\|?\s+"
        r"(0x[0-9a-fA-F]+)\s+\|?\s*(0x[0-9a-fA-F]+)\s*\|?\s*$",
        re.MULTILINE,
    )

    for rx in (pat_offset_first, pat_table):
        for m in rx.finditer(text):
            name = _clean_name(m.group(1))
            size = int(m.group(3), 16)
            if name.lower() in ("name", "partition", "partition_name"):
                continue
            if size <= 0:
                continue
            # keep the largest sighting: gpt dumps sometimes repeat the table
            if name not in parts or size > parts[name]:
                parts[name] = size

    if not parts:
        raise ParseError(
            "no partition table found in the printgpt text - expected lines like\n"
            "  boot_a: Offset: 0x0000000000800000, Length: 0x0000000004000000"
        )
    return parts


def parse_scatter(text):
    """SP Flash Tool scatter: a list of records with partition_name / partition_size."""
    parts = {}
    name = None
    for raw in text.splitlines():
        line = raw.strip().lstrip("-").strip()
        if ":" not in line:
            continue
        key, _, value = line.partition(":")
        key = key.strip().lower()
        value = value.strip()
        if key == "partition_name":
            name = _clean_name(value)
        elif key == "partition_size" and name:
            try:
                size = int(value, 16) if value.lower().startswith("0x") else int(value, 10)
            except ValueError:
                continue
            if size > 0:
                parts[name] = size
            name = None
    if not parts:
        raise ParseError("no partition_name/partition_size pairs found in the scatter file")
    return parts


def parse_gpt_image(path):
    """Parse a raw GPT (disk image, super.img pre-lpunpack, dd of the whole eMMC/UFS)."""
    size_on_disk = os.path.getsize(path)
    with open(path, "rb") as fh:
        head = fh.read(4096 * 2)
        if head[:4] == b"\x3a\xff\x26\xed":
            raise ParseError(
                "%s is a sparse image; convert it first: simg2img %s super.raw.img"
                % (os.path.basename(path), os.path.basename(path))
            )
        if head[:8] != GPT_SIG and head[512:520] != GPT_SIG and head[4096:4104] != GPT_SIG:
            raise ParseError(
                "%s does not start with a GPT header (EFI PART); pass the whole disk "
                "image, not a single partition" % os.path.basename(path)
            )

        # Locate LBA 1 for 512- and 4096-byte sectors.
        for sector in (512, 4096):
            fh.seek(sector)
            hdr = fh.read(92)
            if hdr[:8] != GPT_SIG:
                continue
            (entry_lba,) = struct.unpack_from("<Q", hdr, 72)
            (num_entries,) = struct.unpack_from("<I", hdr, 80)
            (entry_size,) = struct.unpack_from("<I", hdr, 84)
            break
        else:
            raise ParseError("GPT header not found at LBA 1 for 512 or 4096 byte sectors")

        if num_entries == 0 or entry_size < 128 or entry_size > 4096:
            raise ParseError("implausible GPT entry array (num=%d size=%d)" % (num_entries, entry_size))
        if entry_lba * sector > size_on_disk:
            raise ParseError("GPT entry array points past the end of the file (truncated dump?)")

        fh.seek(entry_lba * sector)
        table = fh.read(num_entries * entry_size)

    parts = {}
    for i in range(num_entries):
        off = i * entry_size
        entry = table[off:off + entry_size]
        if len(entry) < 128:
            break
        if entry[:16] == b"\x00" * 16:
            continue
        (first_lba, last_lba) = struct.unpack_from("<QQ", entry, 32)
        raw_name = entry[56:128]
        name = raw_name.decode("utf-16-le", "replace").split("\x00")[0].strip()
        if not name:
            continue
        parts[name] = (last_lba - first_lba + 1) * sector
    if not parts:
        raise ParseError("GPT contained no named partitions")
    return parts


# --------------------------------------------------------------------------- #
# output
# --------------------------------------------------------------------------- #

NEEDED = [
    ("BOARD_BOOTIMAGE_PARTITION_SIZE", "boot"),
    ("BOARD_INIT_BOOT_IMAGE_PARTITION_SIZE", "init_boot"),
    ("BOARD_VENDOR_BOOTIMAGE_PARTITION_SIZE", "vendor_boot"),
    ("BOARD_DTBOIMG_PARTITION_SIZE", "dtbo"),
    ("BOARD_METADATAIMAGE_PARTITION_SIZE", "metadata"),
]


def pick(parts, base):
    """Return the size for `base`, tolerating _a/_b suffixes and a slotless name."""
    for candidate in (base, base + "_a", base + "_b"):
        if candidate in parts:
            return candidate, parts[candidate]
    return None, None


def render(parts, source, group_size):
    problems = []
    warnings = []

    # A/B pairs must match, otherwise the slot the build targets and the slot the
    # bootloader boots have different geometry and the OTA payload will not fit.
    for name in sorted(parts):
        if name.endswith("_a"):
            twin = name[:-2] + "_b"
            if twin in parts and parts[twin] != parts[name]:
                warnings.append(
                    "%s (%d) and %s (%d) differ; lxx521 is A/B and must not"
                    % (name, parts[name], twin, parts[twin])
                )

    _, super_size = pick(parts, "super")
    if super_size is None:
        raise ParseError(
            "partition 'super' is missing from the dump; found: %s"
            % ", ".join(sorted(parts)[:12])
        )

    lines = []
    lines.append("#")
    lines.append("# board/partition_sizes.mk - generated, do not hand-edit.")
    lines.append("#")
    lines.append("# Source : %s" % source)
    lines.append("# Written: %s" % datetime.datetime.now().strftime("%Y-%m-%d %H:%M:%S"))
    lines.append("#")
    lines.append("# Sizes are the exact GPT extents. They are per-firmware-version: re-run")
    lines.append("# tools/gpt_sizes.py after any stock OTA that resizes super.")
    lines.append("#")
    lines.append("")
    lines.append("BOARD_SUPER_PARTITION_SIZE := %d" % super_size)
    if super_size % 4096:
        warnings.append("super size %d is not 4 KiB aligned" % super_size)
    if group_size > super_size:
        problems.append(
            "group size %d exceeds super size %d; the group limit must fit inside super"
            % (group_size, super_size)
        )
    lines.append("BOARD_LXX521_DYNAMIC_SIZE := %d" % group_size)
    lines.append("")

    for variable, base in NEEDED:
        found, value = pick(parts, base)
        if found is None:
            problems.append(
                "partition '%s' (or %s_a / %s_b) is missing from the dump" % (base, base, base)
            )
            continue
        lines.append("# %-8s %10d bytes  0x%08x" % (found, value, value))
        lines.append("%s := %d" % (variable, value))
        if value % 4096:
            warnings.append("%s is %d bytes, not 4 KiB aligned" % (found, value))
        lines.append("")

    # metadata must survive the first boot: it holds the encryption key blobs for
    # /data, so a too-small metadata partition bricks the userdata mount.
    if "metadata" in parts and parts["metadata"] < 16 * 1024 * 1024:
        warnings.append(
            "metadata is only %d bytes; stock Android expects >= 16 MiB for key blobs"
            % parts["metadata"]
        )

    lines.append("# sanity")
    lines.append("BOARD_SUPER_PARTITION_SIZE_IS_4K_ALIGNED := %s"
                 % ("true" if super_size % 4096 == 0 else "false"))
    lines.append("")

    return "\n".join(lines) + "\n", problems, warnings


def print_table(parts):
    width = max(len(n) for n in parts)
    total = 0
    print("%-*s %16s  %16s" % (width, "partition", "bytes", "hex"))
    print("-" * (width + 36))
    for name in sorted(parts):
        size = parts[name]
        total += size
        print("%-*s %16d  0x%016x" % (width, name, size, size))
    print("-" * (width + 36))
    print("%-*s %16d  0x%016x" % (width, "TOTAL", total, total))


def main(argv=None):
    ap = argparse.ArgumentParser(
        description="Generate board/partition_sizes.mk for lxx521 from a GPT dump.",
        epilog="Example: tools/gpt_sizes.py --printgpt gpt.txt --out board/partition_sizes.mk",
    )
    src = ap.add_mutually_exclusive_group(required=True)
    src.add_argument("--printgpt", metavar="FILE", help="mtk printgpt text output")
    src.add_argument("--scatter", metavar="FILE", help="SP Flash Tool scatter file")
    src.add_argument("--gpt", metavar="FILE", help="raw GPT / whole-disk dump")
    ap.add_argument("--out", metavar="FILE", default=None, help="output makefile")
    ap.add_argument("--group-size", metavar="BYTES", type=lambda s: int(s, 0), default=None,
                    help="limit for the lxx521_dynamic group (default: whole super)")
    ap.add_argument("--list", action="store_true", help="print the partition table and exit")
    args = ap.parse_args(argv)

    try:
        if args.printgpt:
            with open(args.printgpt, "r", encoding="utf-8", errors="replace") as fh:
                parts = parse_printgpt(fh.read())
            source = args.printgpt
        elif args.scatter:
            with open(args.scatter, "r", encoding="utf-8", errors="replace") as fh:
                parts = parse_scatter(fh.read())
            source = args.scatter
        else:
            parts = parse_gpt_image(args.gpt)
            source = args.gpt
    except (OSError, ParseError) as exc:
        sys.stderr.write("gpt_sizes: %s\n" % exc)
        return 1

    if args.list:
        print_table(parts)
        return 0

    _, super_size = pick(parts, "super")
    group_size = args.group_size if args.group_size is not None else super_size

    try:
        text, problems, warnings = render(parts, source, group_size)
    except ParseError as exc:
        sys.stderr.write("gpt_sizes: %s\n" % exc)
        return 1

    for w in warnings:
        sys.stderr.write("gpt_sizes: warning: %s\n" % w)
    if problems:
        for p in problems:
            sys.stderr.write("gpt_sizes: error: %s\n" % p)
        sys.stderr.write("gpt_sizes: no makefile written\n")
        return 1

    out = args.out
    if out is None:
        here = os.path.dirname(os.path.abspath(__file__))
        out = os.path.join(here, os.pardir, "board", "partition_sizes.mk")
    out = os.path.normpath(out)
    os.makedirs(os.path.dirname(out) or ".", exist_ok=True)
    with open(out, "w", encoding="utf-8", newline="\n") as fh:
        fh.write(text)

    print("wrote %s" % out)
    print("  super            %d bytes" % super_size)
    print("  dynamic group    %d bytes" % group_size)
    for variable, base in NEEDED:
        found, value = pick(parts, base)
        if found:
            print("  %-16s %d bytes" % (found, value))
    return 0


if __name__ == "__main__":
    sys.exit(main())

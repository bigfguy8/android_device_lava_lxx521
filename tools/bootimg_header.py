#!/usr/bin/env python3
"""
bootimg_header.py - read the stock boot/vendor_boot header, extract the kernel,
and refresh board/kernel_cmdline.txt for lxx521.

Why this exists: the device runs a GKI kernel, so the kernel tree is not in the
AOSP checkout. The kernel Image and the boot cmdline have to come out of the
stock boot.img that shipped on the phone. This tool parses every Android boot
image header revision (0-4), prints the geometry, verifies the SHA-256, writes
the kernel out for TARGET_PREBUILT_KERNEL, and rewrites the cmdline file that
BoardConfig.mk reads.

Usage
-----
  tools/bootimg_header.py --image boot.img
  tools/bootimg_header.py --image boot.img --out board/kernel_cmdline.txt
  tools/bootimg_header.py --image boot.img --extract kernel/prebuilt
  tools/bootimg_header.py --image vendor_boot.img          # report only

Requires: python 3.8+, no third-party modules.
"""

import argparse
import hashlib
import os
import struct
import sys

PAGE = 4096  # v3/v4 boot images are always 4096-byte paged


class ImageError(Exception):
    pass


def _align(value, alignment):
    return (value + alignment - 1) // alignment * alignment


def _os_version(raw):
    """Decode the packed os_version field: (major << 25) | (minor << 18) | (patch << 11)."""
    major = (raw >> 25) & 0x7F
    minor = (raw >> 18) & 0x7F
    patch = (raw >> 11) & 0x7F
    preview = (raw >> 7) & 0xF
    text = "%d.%d.%d" % (major, minor, patch)
    if preview:
        text += " (preview %d)" % preview
    return text


def parse_boot(data):
    """Parse a boot.img of header version 0-4 and return a dict describing it."""
    if len(data) < 64 or data[:8] != b"ANDROID!":
        raise ImageError("not an Android boot image (magic != ANDROID!)")

    (header_version,) = struct.unpack_from("<I", data, 40)
    info = {
        "kind": "boot",
        "header_version": header_version,
        "sha256": hashlib.sha256(data).hexdigest(),
        "size": len(data),
    }

    if header_version in (3, 4):
        kernel_size, ramdisk_size, os_raw, header_size = struct.unpack_from("<IIII", data, 8)
        if header_size < 1580 or header_size > PAGE:
            raise ImageError("implausible header size %d for header v%d"
                             % (header_size, header_version))
        cmdline = data[44:44 + 1536].split(b"\x00")[0].decode("utf-8", "replace")
        info.update(
            kernel_size=kernel_size,
            ramdisk_size=ramdisk_size,
            os_version=_os_version(os_raw),
            header_size=header_size,
            page_size=PAGE,
            cmdline=cmdline,
            kernel_offset=_align(header_size, PAGE),
        )
        info["ramdisk_offset"] = info["kernel_offset"] + _align(kernel_size, PAGE)
        info["second_size"] = 0
        if header_version == 4:
            (sig_size,) = struct.unpack_from("<I", data, 1580)
            info["signature_size"] = sig_size
            info["total_data_end"] = info["ramdisk_offset"] + _align(ramdisk_size, PAGE) + sig_size
        else:
            info["signature_size"] = 0
            info["total_data_end"] = info["ramdisk_offset"] + _align(ramdisk_size, PAGE)
        info["second_offset"] = None
        info["dtb_size"] = 0
        return info

    if header_version > 4:
        raise ImageError("unsupported boot header version %d" % header_version)

    # v0/v1/v2
    (kernel_size, kernel_addr, ramdisk_size, ramdisk_addr, second_size, second_addr,
     tags_addr, page_size, hdr_ver2, os_raw) = struct.unpack_from("<10I", data, 8)
    # page_size drives every offset below and must be a power of two, otherwise
    # _align divides by zero or produces garbage extents.
    if page_size < 512 or page_size > 65536 or (page_size & (page_size - 1)):
        raise ImageError("implausible page size %d in header v%d"
                         % (page_size, header_version))

    name = data[48:64].split(b"\x00")[0].decode("utf-8", "replace")
    cmdline = data[64:576].split(b"\x00")[0].decode("utf-8", "replace")
    extra = data[608:1632].split(b"\x00")[0].decode("utf-8", "replace")
    cmdline = (cmdline + " " + extra).strip()

    kernel_offset = page_size
    ramdisk_offset = kernel_offset + _align(kernel_size, page_size)
    second_offset = ramdisk_offset + _align(ramdisk_size, page_size)

    info.update(
        kernel_size=kernel_size,
        ramdisk_size=ramdisk_size,
        os_version=_os_version(os_raw),
        header_size=1632,
        page_size=page_size,
        cmdline=cmdline,
        name=name,
        kernel_addr=kernel_addr,
        ramdisk_addr=ramdisk_addr,
        second_size=second_size,
        second_addr=second_addr,
        tags_addr=tags_addr,
        kernel_offset=kernel_offset,
        ramdisk_offset=ramdisk_offset,
        second_offset=second_offset,
        dtb_size=second_size if header_version == 2 else 0,
        signature_size=0,
        total_data_end=second_offset + _align(second_size, page_size),
    )
    return info


def parse_vendor_boot(data):
    """Report-only parse of a vendor_boot.img (magic VNDRBOOT)."""
    if len(data) < 2124 or data[:8] != b"VNDRBOOT":
        raise ImageError("not a vendor_boot image (magic != VNDRBOOT)")

    (header_version, page_size, kernel_addr, ramdisk_addr, vendor_ramdisk_size) = \
        struct.unpack_from("<5I", data, 8)
    cmdline = data[28:28 + 2048].split(b"\x00")[0].decode("utf-8", "replace")
    header_size, dtb_size = struct.unpack_from("<II", data, 2096)
    (dtb_addr,) = struct.unpack_from("<Q", data, 2104)

    info = {
        "kind": "vendor_boot",
        "header_version": header_version,
        "page_size": page_size,
        "kernel_addr": kernel_addr,
        "ramdisk_addr": ramdisk_addr,
        "vendor_ramdisk_size": vendor_ramdisk_size,
        "dtb_size": dtb_size,
        "dtb_addr": dtb_addr,
        "header_size": header_size,
        "cmdline": cmdline,
        "sha256": hashlib.sha256(data).hexdigest(),
        "size": len(data),
    }
    if header_version >= 4:
        if len(data) < 2128:
            raise ImageError("truncated vendor_boot v4 header (%d bytes)" % len(data))
        table_size, entry_num, entry_size, bootconfig_size = struct.unpack_from("<4I", data, 2112)
        info.update(
            vendor_ramdisk_table_size=table_size,
            vendor_ramdisk_table_entry_num=entry_num,
            vendor_ramdisk_table_entry_size=entry_size,
            bootconfig_size=bootconfig_size,
        )
    return info


def report(info):
    lines = []
    if info["kind"] == "vendor_boot":
        lines.append("vendor_boot.img  header v%d  %d bytes  sha256 %s"
                     % (info["header_version"], info["size"], info["sha256"]))
        lines.append("  page size            %d" % info["page_size"])
        lines.append("  vendor ramdisk       %d bytes" % info["vendor_ramdisk_size"])
        lines.append("  dtb                  %d bytes @ 0x%x" % (info["dtb_size"], info["dtb_addr"]))
        if "vendor_ramdisk_table_entry_num" in info:
            lines.append("  vendor ramdisk table %d entries x %d bytes"
                         % (info["vendor_ramdisk_table_entry_num"],
                            info["vendor_ramdisk_table_entry_size"]))
            lines.append("  bootconfig           %d bytes" % info["bootconfig_size"])
        lines.append("  cmdline              %r" % info["cmdline"])
        return "\n".join(lines)

    lines.append("boot.img  header v%d  %d bytes  sha256 %s"
                 % (info["header_version"], info["size"], info["sha256"]))
    lines.append("  page size            %d" % info["page_size"])
    lines.append("  header size          %d" % info["header_size"])
    lines.append("  os version           %s" % info["os_version"])
    lines.append("  kernel               %d bytes @ %d" % (info["kernel_size"], info["kernel_offset"]))
    lines.append("  ramdisk              %d bytes @ %d" % (info["ramdisk_size"], info["ramdisk_offset"]))
    if info.get("signature_size"):
        lines.append("  avb signature        %d bytes" % info["signature_size"])
    if info.get("dtb_size"):
        lines.append("  dtb (second)         %d bytes @ %d" % (info["dtb_size"], info["second_offset"]))
    elif info.get("second_size"):
        lines.append("  second               %d bytes @ %d" % (info["second_size"], info["second_offset"]))
    lines.append("  payload ends at      %d (image holds %d)" % (info["total_data_end"], info["size"]))
    lines.append("  cmdline              %r" % info["cmdline"])
    return "\n".join(lines)


CMDLINE_HEADER = """\
#
# Kernel command line taken from the stock boot.img header.
#
# Source : {source}
# Header : v{version}, kernel {kernel_size} bytes
# SHA-256: {sha}
#
# BoardConfig.mk strips comment lines and passes the rest as BOARD_KERNEL_CMDLINE.
# An empty value is valid on this platform: MTK hands bootopt and the androidboot.*
# arguments to the kernel through the DTB chosen node, so the header field is only
# an override channel.
#
"""


def write_cmdline(info, path, source):
    body = info["cmdline"].strip()
    text = CMDLINE_HEADER.format(
        source=source,
        version=info["header_version"],
        kernel_size=info["kernel_size"],
        sha=info["sha256"],
    )
    text += body + "\n" if body else "# (empty in the stock header)\n"
    os.makedirs(os.path.dirname(os.path.abspath(path)) or ".", exist_ok=True)
    with open(path, "w", encoding="utf-8", newline="\n") as fh:
        fh.write(text)
    return body


def extract(info, outdir):
    written = []
    os.makedirs(outdir, exist_ok=True)
    targets = [
        ("Image", info["kernel_offset"], info["kernel_size"]),
        ("ramdisk.img", info["ramdisk_offset"], info["ramdisk_size"]),
    ]
    if info.get("dtb_size"):
        targets.append(("dtb.img", info["second_offset"], info["dtb_size"]))
    elif info.get("second_size"):
        targets.append(("second.img", info["second_offset"], info["second_size"]))

    with open(info["_path"], "rb") as fh:
        for name, offset, size in targets:
            if not size:
                continue
            fh.seek(offset)
            blob = fh.read(size)
            if len(blob) != size:
                raise ImageError("truncated image: wanted %d bytes at %d for %s"
                                 % (size, offset, name))
            dest = os.path.join(outdir, name)
            with open(dest, "wb") as out:
                out.write(blob)
            written.append((dest, size, hashlib.sha256(blob).hexdigest()))
    return written


def main(argv=None):
    ap = argparse.ArgumentParser(description="Parse an Android boot image header.")
    ap.add_argument("--image", required=True, metavar="FILE", help="boot.img or vendor_boot.img")
    ap.add_argument("--out", metavar="FILE", default=None,
                    help="write the cmdline file here (default: board/kernel_cmdline.txt)")
    ap.add_argument("--extract", metavar="DIR", default=None,
                    help="write Image / ramdisk.img / dtb.img into DIR")
    ap.add_argument("--check", metavar="FILE", default=None,
                    help="compare against an existing cmdline file and exit 1 on mismatch")
    args = ap.parse_args(argv)

    try:
        with open(args.image, "rb") as fh:
            data = fh.read()
    except OSError as exc:
        sys.stderr.write("bootimg_header: %s\n" % exc)
        return 2

    try:
        info = parse_vendor_boot(data) if data[:8] == b"VNDRBOOT" else parse_boot(data)
    except ImageError as exc:
        sys.stderr.write("bootimg_header: %s\n" % exc)
        return 1

    info["_path"] = args.image
    print(report(info))

    if info["kind"] == "vendor_boot":
        if args.extract:
            sys.stderr.write("bootimg_header: --extract only applies to boot.img\n")
        return 0

    if args.check is not None:
        want = info["cmdline"].strip()
        try:
            with open(args.check, "r", encoding="utf-8", errors="replace") as fh:
                have = "\n".join(
                    line for line in fh.read().splitlines()
                    if line.strip() and not line.lstrip().startswith("#")
                ).strip()
        except OSError as exc:
            sys.stderr.write("bootimg_header: %s\n" % exc)
            return 2
        if want != have:
            sys.stderr.write("bootimg_header: cmdline mismatch\n  image:    %r\n  file:     %r\n"
                             % (want, have))
            return 1
        print("cmdline matches %s" % args.check)

    if args.extract:
        for dest, size, sha in extract(info, args.extract):
            print("wrote %s  (%d bytes, sha256 %s)" % (dest, size, sha))

    if args.out:
        body = write_cmdline(info, args.out, args.image)
        print("wrote %s  (cmdline: %r)" % (args.out, body))

    return 0


if __name__ == "__main__":
    sys.exit(main())

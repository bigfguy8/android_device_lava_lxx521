#!/usr/bin/env python3
"""
gen_vendor_makefiles.py - turn proprietary-files.txt + the extracted blob tree
into the two makefiles the build consumes.

    vendor/lava/lxx521/lxx521-vendor.mk   PRODUCT_COPY_FILES for every blob
    vendor/lava/lxx521/Android.bp         soong_namespace + toybox symlinks

Design note - why PRODUCT_COPY_FILES instead of cc_prebuilt_library_shared
-------------------------------------------------------------------------
The vendor image has to stay byte-identical to stock. MTK's HAL binaries link
against libraries whose names also exist in AOSP (libbase, liblog, libutils,
libstagefright_bufferpool@2.0.1). If they are declared as Soong modules the
module names collide with the platform ones, and the ELF prebuilt is re-stripped
on install. Copying the exact stock file is both simpler and more faithful, and
it removes the whole class of "vendor lib X is missing at dlopen" failures.
The one thing PRODUCT_COPY_FILES cannot express is a symlink, which is why the
toybox applets are emitted as `symlinks:` on a single prebuilt binary.

Usage
-----
  tools/gen_vendor_makefiles.py                  # generate
  tools/gen_vendor_makefiles.py --check          # verify extraction only
  tools/gen_vendor_makefiles.py --root /aosp     # explicit build root

Requires: python 3.8+, no third-party modules.
"""

import argparse
import os
import sys

DEVICE_PATH = "device/lava/lxx521"
VENDOR_PATH = "vendor/lava/lxx521"
PROPRIETARY = "proprietary"

COPY_ROOTS = {
    "vendor/": "$(TARGET_COPY_OUT_VENDOR)/",
    "system/": "$(TARGET_COPY_OUT_SYSTEM)/",
    "system_ext/": "$(TARGET_COPY_OUT_SYSTEM_EXT)/",
    "product/": "$(TARGET_COPY_OUT_PRODUCT)/",
    "odm/": "$(TARGET_COPY_OUT_ODM)/",
}


def find_root():
    """Locate the Android build root from the script location or the environment."""
    env = os.environ.get("ANDROID_BUILD_TOP") or os.environ.get("ANDROID_BUILD_ROOT")
    if env and os.path.isdir(os.path.join(env, DEVICE_PATH)):
        return os.path.abspath(env)
    # device/lava/lxx521/tools/gen_vendor_makefiles.py -> up 4
    here = os.path.dirname(os.path.abspath(__file__))
    return os.path.abspath(os.path.join(here, "..", "..", "..", ".."))


def read_manifest(path):
    entries = []
    with open(path, "r", encoding="utf-8", errors="replace") as fh:
        for line in fh:
            line = line.strip()
            if not line or line.startswith("#"):
                continue
            entries.append(line)
    return entries


def dest_for(entry):
    for prefix, target in COPY_ROOTS.items():
        if entry.startswith(prefix):
            return target + entry[len(prefix):]
    return None


def main(argv=None):
    ap = argparse.ArgumentParser(description="Generate lxx521-vendor.mk and Android.bp.")
    ap.add_argument("--root", default=None, help="Android build root (default: auto)")
    ap.add_argument("--check", action="store_true",
                    help="only verify that the manifest matches the extracted tree")
    ap.add_argument("--allow-missing", action="store_true",
                    help="generate even when blobs are missing (not recommended)")
    args = ap.parse_args(argv)

    root = os.path.abspath(args.root) if args.root else find_root()
    device = os.path.join(root, DEVICE_PATH)
    vendor = os.path.join(root, VENDOR_PATH)
    blob_root = os.path.join(vendor, PROPRIETARY)
    manifest = os.path.join(device, "proprietary-files.txt")
    applets_file = os.path.join(device, "board", "toybox-applets.txt")

    if not os.path.isfile(manifest):
        sys.stderr.write("gen_vendor_makefiles: missing %s\n" % manifest)
        return 2

    entries = read_manifest(manifest)
    if not entries:
        sys.stderr.write("gen_vendor_makefiles: %s has no entries\n" % manifest)
        return 2

    missing = []
    unmapped = []
    pairs = []
    for entry in entries:
        dest = dest_for(entry)
        if dest is None:
            unmapped.append(entry)
            continue
        src = os.path.join(blob_root, entry)
        if not os.path.isfile(src):
            missing.append(entry)
        pairs.append((entry, dest))

    applets = []
    if os.path.isfile(applets_file):
        applets = read_manifest(applets_file)

    toybox_rel = "vendor/bin/toybox_vendor"
    toybox_src = os.path.join(blob_root, toybox_rel)
    toybox_present = os.path.isfile(toybox_src)

    if args.check:
        ok = True
        if missing:
            ok = False
            sys.stderr.write("gen_vendor_makefiles: %d of %d blobs are missing\n"
                             % (len(missing), len(entries)))
            for m in missing[:20]:
                sys.stderr.write("  missing %s\n" % os.path.join(VENDOR_PATH, PROPRIETARY, m))
            if len(missing) > 20:
                sys.stderr.write("  ... and %d more\n" % (len(missing) - 20))
        if unmapped:
            ok = False
            for u in unmapped:
                sys.stderr.write("  unmapped destination: %s\n" % u)
        if not toybox_present:
            sys.stderr.write("  note: %s/%s is not extracted, toybox applets will be skipped\n"
                             % (PROPRIETARY, toybox_rel))
        if ok:
            print("ok: %d blobs present, %d toybox applets, %d unmapped"
                  % (len(entries), len(applets), len(unmapped)))
            return 0
        return 1

    if missing and not args.allow_missing:
        sys.stderr.write(
            "gen_vendor_makefiles: %d blobs are not extracted yet - refusing to write a\n"
            "makefile that installs a half-populated vendor image.\n"
            "Run ./extract-files.sh -s <stock-dump-dir> first, or pass --check to list them.\n"
            % len(missing)
        )
        return 1

    os.makedirs(vendor, exist_ok=True)

    # ---------------------------------------------------------------- vendor.mk
    lines = []
    lines.append("#")
    lines.append("# lxx521-vendor.mk - generated by tools/gen_vendor_makefiles.py, do not edit.")
    lines.append("#")
    lines.append("# %d blobs extracted from the builder's own stock vendor dump" % len(pairs))
    lines.append("#")
    lines.append("")
    lines.append("PRODUCT_SOONG_NAMESPACES += %s" % VENDOR_PATH)
    lines.append("")

    # The module (and its `symlinks:`) only exists when there are applets to
    # point at it. If the applet list is empty but the binary was extracted
    # (dump lost its symlinks), fall back to copying the binary verbatim -
    # otherwise toybox_vendor would silently vanish from the image.
    emit_module = toybox_present and bool(applets)
    if emit_module:
        lines.append("PRODUCT_PACKAGES += toybox_vendor_lxx521")
        lines.append("")

    copies = [
        (entry, dest) for entry, dest in pairs
        if not (entry == toybox_rel and emit_module)
    ]

    lines.append("PRODUCT_COPY_FILES += \\")
    for i, (entry, dest) in enumerate(copies):
        src = "%s/%s/%s" % (VENDOR_PATH, PROPRIETARY, entry)
        sep = " \\" if i < len(copies) - 1 else ""
        lines.append("    %s:%s%s" % (src, dest, sep))
    lines.append("")
    lines.append("# Everything above is copied verbatim: no strip, no ELF rewrite, no")
    lines.append("# dependency on a matching AOSP module. The vendor image the port boots")
    lines.append("# against is therefore the same one Lava shipped, minus build.prop and")
    lines.append("# the compiled SELinux policy (both regenerated by this tree).")
    lines.append("")

    with open(os.path.join(vendor, "lxx521-vendor.mk"), "w", encoding="utf-8", newline="\n") as fh:
        fh.write("\n".join(lines))

    # ------------------------------------------------------------------ Android.bp
    bp = []
    bp.append("//")
    bp.append("// Android.bp - generated by tools/gen_vendor_makefiles.py, do not edit.")
    bp.append("//")
    bp.append("// The blob tree itself is installed with PRODUCT_COPY_FILES (lxx521-vendor.mk).")
    bp.append("// This file only exists for the one construct copy rules cannot express:")
    bp.append("// the toybox applet symlinks in /vendor/bin.")
    bp.append("//")
    bp.append("")
    bp.append("soong_namespace {")
    bp.append("}")
    bp.append("")
    if emit_module:
        bp.append("cc_prebuilt_binary {")
        bp.append("    name: \"toybox_vendor_lxx521\",")
        bp.append("    stem: \"toybox_vendor\",")
        bp.append("    srcs: [\"%s/%s\"]," % (PROPRIETARY, toybox_rel))
        bp.append("    vendor: true,")
        bp.append("    strip: {")
        bp.append("        none: true,")
        bp.append("    },")
        bp.append("    check_elf_files: false,")
        bp.append("    symlinks: [")
        for i, applet in enumerate(applets):
            comma = "," if i < len(applets) - 1 else ""
            bp.append("        \"%s\"%s" % (applet, comma))
        bp.append("    ],")
        bp.append("}")
        bp.append("")

    with open(os.path.join(vendor, "Android.bp"), "w", encoding="utf-8", newline="\n") as fh:
        fh.write("\n".join(bp))

    print("wrote %s/lxx521-vendor.mk  (%d copy entries)" % (VENDOR_PATH, len(copies)))
    print("wrote %s/Android.bp        (%d toybox applets, module %s)"
          % (VENDOR_PATH, len(applets) if emit_module else 0,
             "toybox_vendor_lxx521" if emit_module else "omitted"))
    if unmapped:
        sys.stderr.write("gen_vendor_makefiles: %d manifest entries have no destination mapping\n"
                         % len(unmapped))
    return 0


if __name__ == "__main__":
    sys.exit(main())

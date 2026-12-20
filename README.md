# LineageOS 22.x device tree - Lava Play Ultra 5G (`lxx521`)

Device tree for the **Lava Play Ultra 5G** (`LXX521` / `lxx521`), MediaTek MT6878
(Dimensity 7300), targeting **LineageOS 22.x (Android 15, API 35)**.

> **Status:** bring-up tree, provenance-remediated 2026-12-20. **This tree ships
> no stock-derived data.** Every device-specific input - fstab, properties, blob
> manifest, partition sizes, kernel, display overlay, VINTF overlay, product
> identity - is generated locally by the builder from their own firmware dump or
> their own unit. The tree hard-errors at `lunch` until each input exists. The
> source tree and helpers are syntax-checked and functionally tested on
> synthetic fixtures, but this tree has **not been built or flashed
> end-to-end** in its current state. See [Validation status](#validation-status).

---

## Provenance posture (remediation 2026-12-20)

An earlier revision of this tree carried stock-derived content directly: a
verbatim fstab transcription, a stock kernel defconfig copy, stock property
values, a stock blob-path manifest, a display calibration overlay, a VINTF
matrix transcribed from the stock vendor manifest, stock product-identity
strings, and stock binary names in the sepolicy labels. None of that had a
demonstrated redistribution grant, so the remediation removed all of it and
replaced each item with a generator that derives the value locally, on the
builder's machine, from the builder's own firmware:

| Was shipped (now removed) | Now | Generator |
|---|---|---|
| `fstab.mt6878` (verbatim transcription) | `board/fstab.mt6878` (gitignored, generated) | `tools/gen_fstab.py` |
| `vendor_props.mk` (stock prop values) | `vendor_props.mk` (gitignored, generated) | `tools/gen_props.py` |
| `system.prop` (stock SurfaceFlinger/display values) | `system.prop` (gitignored, generated) | `tools/gen_props.py --system` |
| `proprietary-files.txt` (stock path listing) | `proprietary-files.txt` (gitignored, generated) | `tools/gen_manifest.py` |
| `tools/toybox-applets.txt` (stock symlink listing) | `board/toybox-applets.txt` (generated - symlink targets are detected, not transcribed) | `tools/gen_manifest.py` |
| `tools/blob-exclusions.txt` (stock audit trail) | `board/blob-exclusions.report` (generated) | `tools/gen_manifest.py` |
| `kernel/lxx521_defconfig` (stock config copy) | builder supplies their own (dump `/proc/config.gz` or take the vendor's GPL drop) | - |
| `overlay/.../config.xml` (stock display calibration) | regenerated locally from `dumpsys display` | manual - [Display overlay](#display-overlay) |
| `vintf/framework_compatibility_matrix.xml` (transcribed from stock manifest) | regenerated locally from the unit's own manifest | manual - [VINTF overlay](#vintf-overlay) |
| product identity in `lineage_lxx521.mk` (brand/model/manufacturer) | `board/device_identity.mk` (gitignored, hand-written from `getprop`) | manual - [Device identity](#device-identity) |
| stock binary names in `sepolicy/vendor/file_contexts` | generic MTK naming patterns shipped; per-extraction labels generated into `sepolicy/vendor/stock/` | `tools/gen_manifest.py` |
| stock build fingerprint / kernel version / board names in comments | removed; comments describe the derivation, not the stock values | - |

What remains in the tree is original work: the build logic, the tooling, the
permissive `mtk_hal` policy design, the init/recovery rc actions, and the
documentation. Public platform facts (MT6878, Dimensity 7300, Mali-G615, MTK
HAL naming conventions, AOSP config names) are kept because they are public
product/interface vocabulary, not stock-build data. Judgment calls and
remaining uncertainties are listed under
[Provenance and remediation](#provenance-and-remediation).

---

## Device compatibility

| item | value |
|---|---|
| device | Lava Play Ultra 5G, model LXX521 (`lxx521`) |
| SoC / GPU | MediaTek MT6878 (Dimensity 7300) / Mali-G615 |
| CPU / ABI | arm64 only (64-bit userspace); confirm `ro.product.cpu.abilist`, `ro.zygote` on your unit |
| target | LineageOS 22.x (Android 15, API 35); confirm `ro.product.first_api_level` and `ro.vendor.api_level` on your unit |
| partitions | A/B, dynamic `super`, no dedicated recovery partition (`BOARD_USES_RECOVERY_AS_BOOT` is repo-checked in `BoardConfig.mk`); confirm layout with your own GPT dump |
| kernel | stock GKI; the exact version, module payload and module location are firmware-specific and are NOT recorded in this tree - read them from your unit (`uname -r`, `lsmod`, the stock dump) |

### Why Android 15 and not Android 14

The stock vendor manifest on this platform targets FCM level 8 (the Android 15
compatibility matrix); an Android 14 framework only ships FCM 7 and rejects it.
The stock vendor image is one Treble level behind the system (`ro.vendor.api_level`
34 vs system API 35), which is the supported combination here. Verify both on
your unit before building.

---

## Where each device-specific value comes from

Nothing below is stored in this repository. Each row is the command that
derives the value from hardware you legally possess:

| value | derivation |
|---|---|
| partition sizes | `mtk printgpt` / firmware scatter -> `tools/gpt_sizes.py` |
| fstab | unpacked stock vendor image -> `tools/gen_fstab.py` |
| vendor + system props | unpacked stock `build.prop` files -> `tools/gen_props.py` |
| blob manifest, toybox applets, exclusions, stock sepolicy labels | unpacked stock vendor tree -> `tools/gen_manifest.py` |
| kernel `Image` + cmdline | stock `boot.img` -> `tools/bootimg_header.py` |
| `dtbo.img` | `adb exec-out dd if=/dev/block/by-name/dtbo_a of=dtbo.img` |
| display overlay (cutout, refresh, brightness) | `adb shell dumpsys display` -> [Display overlay](#display-overlay) |
| VINTF overlay | `adb pull /vendor/etc/vintf/manifest.xml` -> [VINTF overlay](#vintf-overlay) |
| product identity | `adb shell getprop` -> [Device identity](#device-identity) |
| kernel module payload/location | stock dump (`ls -R` for `*.ko`) - unconfirmed on this platform; see [Known limitations](#known-limitations) |

---

## Repository layout

| path | purpose |
|---|---|
| `.gitattributes` | forces LF text in repo and checkout; binary guards |
| `.gitignore` | excludes generated/prebuilt inputs, images, caches |
| `BoardConfig.mk` | arch, GKI kernel mode switch, dynamic partitions, AVB, erofs, recovery-as-boot, hard checks for every generated input |
| `AndroidProducts.mk` | lunch choices |
| `lineage_lxx521.mk` | product skeleton; includes the local `board/device_identity.mk` |
| `device.mk` | generated-input hard checks, overlay/fstab/init copies, DSDS |
| `board/kernel_cmdline.txt` | cmdline placeholder; refreshed by `tools/bootimg_header.py` |
| `board/` (generated, gitignored) | `partition_sizes.mk`, `fstab.mt6878`, `toybox-applets.txt`, `blob-exclusions.report`, `device_identity.mk` |
| `tools/gpt_sizes.py` | GPT / scatter -> `board/partition_sizes.mk` |
| `tools/bootimg_header.py` | boot header v0-v4 parser -> kernel + cmdline |
| `tools/gen_manifest.py` | stock dump -> blob manifest + applets + exclusions + stock sepolicy labels |
| `tools/gen_fstab.py` | stock dump -> `board/fstab.mt6878` (system_dlkm lines commented) |
| `tools/gen_props.py` | stock dump -> `vendor_props.mk` + `system.prop` |
| `tools/gen_vendor_makefiles.py` | blob tree -> `lxx521-vendor.mk` + `Android.bp` |
| `tools/build_stock_dump.sh` | stock `super.img` -> per-partition dump directory |
| `extract-files.sh` | stock dump -> `vendor/lava/lxx521/proprietary` |
| `rootdir/etc/init.lxx521.rc` | restorecon of the MTK mounts, `/data/vendor/mtklog` (see [Known limitations](#known-limitations) - not imported as placed) |
| `recovery/root/init.recovery.mt6878.rc` | recovery init (copied to ramdisk root) |
| `sepolicy/vendor/` | permissive `mtk_hal` domain + generic MTK label patterns; `stock/` (gitignored, generated) holds per-extraction labels |
| `overlay/`, `vintf/` (gitignored, local) | display overlay + FCM overlay, regenerated per builder |

---

## What is not included

- **Any stock-derived data** - by design, see [Provenance posture](#provenance-posture-remediation-2026-12-20).
- **Stock firmware package** (`super.img`, `boot.img`, vendor images, scatter, etc.).
- **Proprietary vendor blobs** - extracted locally into `vendor/lava/lxx521/proprietary`.
- **Generated/prebuilt artifacts:** `kernel/prebuilt/Image`, `kernel/prebuilt/dtbo.img`,
  `board/partition_sizes.mk`, `board/fstab.mt6878`, `board/device_identity.mk`,
  `board/toybox-applets.txt`, `board/blob-exclusions.report`, `vendor_props.mk`,
  `system.prop`, `proprietary-files.txt`, `overlay/.../config.xml`,
  `vintf/framework_compatibility_matrix.xml`, `vendor/lava/lxx521/lxx521-vendor.mk`,
  `vendor/lava/lxx521/Android.bp`.
- **Stock kernel-module payload and `init_boot.img` / `vendor_boot.img`** - the
  images stay stock and are not built or flashed by this tree.
- **A license file or copyright grant.** No `LICENSE` file is included; see
  [Provenance and remediation](#provenance-and-remediation).

---

## Prerequisites

- A Linux build host with a working **LineageOS 22.x / Android 15** source tree
  (`repo init -u https://github.com/LineageOS/android.git -b lineage-22.2`,
  `repo sync -c -j8`) and the packages required by the LineageOS build guide.
- This repository checked out at `device/lava/lxx521`.
- A writable `vendor/lava/lxx521` staging path for generated blobs/makefiles.
- **Python 3.8+** for `tools/*.py` (standard library only).
- `adb` and `fastboot` for device work and flashing.
- A legally obtained stock firmware package for your exact unit build
  (contains `super.img` and/or partition images). The tree records no firmware
  version - use the build string your unit reports (`ro.build.display.id`).
- For stock dump extraction: `lpunpack` (AOSP `system/extras/partition_tools` or
  `otatools.zip`), optional `simg2img`, `fsck.erofs` (erofs-utils >= 1.6) or
  `debugfs` (e2fsprogs). On Debian/Ubuntu:
  `apt install android-sdk-libsparse-utils erofs-utils e2fsprogs`.
- For per-unit GPT sizes: `mtkclient` (`mtk printgpt`) or the firmware scatter file.
- A backup of per-unit NV partitions (`nvram`, `nvdata`, `nvcfg`, `proinfo`,
  `persist`, `protect1/2`) before flashing anything. These are not reproducible
  from firmware and are never committed.
- An unlocked bootloader for the first install. Unlocking **wipes userdata**.

If files were copied from a Windows host, restore executable bits first:

```bash
chmod +x device/lava/lxx521/extract-files.sh device/lava/lxx521/tools/*.sh
```

---

## Build instructions

Run these commands from the root of the LineageOS/AOSP checkout. Every step
after step 0 produces a gitignored local input; `lunch` hard-errors until all
of them exist, by design.

### 0. Place the tree

```bash
mkdir -p device/lava vendor/lava
git clone <this-repository-url> device/lava/lxx521
mkdir -p vendor/lava/lxx521
```

### 1. Device identity

Write `device/lava/lxx521/board/device_identity.mk` from your unit (values are
yours to choose; the stock values are what your unit's `getprop` reports):

```bash
adb shell getprop ro.product.brand         # PRODUCT_BRAND
adb shell getprop ro.product.model         # PRODUCT_MODEL
adb shell getprop ro.product.manufacturer  # PRODUCT_MANUFACTURER
adb shell getprop ro.product.name          # PRODUCT_SYSTEM_NAME
adb shell getprop ro.product.device        # PRODUCT_SYSTEM_DEVICE
                                           # + TARGET_OTA_ASSERT_DEVICE
```

```make
# board/device_identity.mk - example shape; fill from your unit
PRODUCT_BRAND := <brand>
PRODUCT_MODEL := <model>
PRODUCT_MANUFACTURER := <manufacturer>
PRODUCT_SYSTEM_NAME := <product.name>
PRODUCT_SYSTEM_DEVICE := <product.device>
TARGET_OTA_ASSERT_DEVICE := <product.device>,lxx521
```

Matching the stock `ro.build.fingerprint` is a builder decision: it affects
Play Integrity and how the ROM identifies itself. This tree does not encode it.

### 2. Generate partition sizes

From the actual unit's GPT (preferred before flashing):

```bash
mtk printgpt > gpt.txt
python3 device/lava/lxx521/tools/gpt_sizes.py \
    --printgpt gpt.txt \
    --out device/lava/lxx521/board/partition_sizes.mk
```

Or from the firmware scatter:

```bash
python3 device/lava/lxx521/tools/gpt_sizes.py \
    --scatter <MT6878_Android_scatter.xml> \
    --out device/lava/lxx521/board/partition_sizes.mk
```

Re-derive from the actual unit and diff before flashing if the firmware package
or `super` size is not known to match the device.

### 3. Unpack the stock firmware

`/vendor` is permission-restricted on the stock user build, so the inputs come
from unpacked firmware images, not `adb pull`. Use `--all` so the system
partition is unpacked too (needed for `system.prop` in step 4):

```bash
device/lava/lxx521/tools/build_stock_dump.sh \
    --firmware <firmware-package-dir> \
    --out ~/lxx521-dump --all
```

### 4. Generate the device inputs

```bash
python3 device/lava/lxx521/tools/gen_manifest.py --dump ~/lxx521-dump
python3 device/lava/lxx521/tools/gen_fstab.py    --dump ~/lxx521-dump
python3 device/lava/lxx521/tools/gen_props.py    --dump ~/lxx521-dump --system
```

This writes `proprietary-files.txt`, `board/fstab.mt6878`, `vendor_props.mk`,
`system.prop`, `board/toybox-applets.txt`, `board/blob-exclusions.report` and
`sepolicy/vendor/stock/file_contexts`. Review
`board/blob-exclusions.report` - it lists what was skipped and why.

**Cross-check the props against the running unit** before building:
`adb shell getprop` output should match `vendor_props.mk` for every key. The
generated set is a *filter* of the stock `build.prop`, not a curation of it;
keys the vendor needs at runtime that live outside the filter prefixes must be
added by hand.

### 5. Extract the blobs

```bash
device/lava/lxx521/extract-files.sh -s ~/lxx521-dump
```

This copies the manifest blobs under `vendor/lava/lxx521/proprietary/` and
regenerates `vendor/lava/lxx521/lxx521-vendor.mk` and
`vendor/lava/lxx521/Android.bp`. Verify only:

```bash
device/lava/lxx521/extract-files.sh -s ~/lxx521-dump --check
```

Missing blobs are fatal; do not build with a partial extraction. Kernel modules
are not extracted or installed by these steps; confirm the stock module payload
and partition before building or flashing (see [Known limitations](#known-limitations)).

### 6. Extract the stock kernel, cmdline, and DTBO

```bash
python3 device/lava/lxx521/tools/bootimg_header.py \
    --image ~/lxx521-dump/_bootimages/boot.img \
    --extract device/lava/lxx521/kernel/prebuilt \
    --out device/lava/lxx521/board/kernel_cmdline.txt
```

Copy the stock `dtbo.img` from the firmware package, or dump it from the running
stock ROM:

```bash
adb exec-out dd if=/dev/block/by-name/dtbo_a of=device/lava/lxx521/kernel/prebuilt/dtbo.img
```

`tools/bootimg_header.py` prints the real header geometry and payload SHA-256 -
cross-check the `BOARD_KERNEL_*` offsets in `BoardConfig.mk` against it.

Optional kernel mode B (source build): place a matching `kernel/mediatek/mt6878`
source tree (with `arch/arm64/Makefile`) in the checkout and supply the defconfig
yourself - dump your unit's `/proc/config.gz` or take the vendor's GPL drop:

```bash
mkdir -p kernel/mediatek/mt6878/arch/arm64/configs
# e.g. adb shell "zcat /proc/config.gz" > .../lxx521_defconfig
```

Mode A (prebuilt stock `Image`, the default) never reads the defconfig. Mode B
only works if module vermagic and `CONFIG_MODVERSIONS` CRCs match the stock
modules.

### 7. Display overlay

The cutout geometry, peak refresh rate and auto-brightness curve are panel
facts of your unit. Read them and write
`device/lava/lxx521/overlay/frameworks/base/core/res/res/values/config.xml`:

```bash
adb shell dumpsys display            # cutoutPathParserInfo, supportedModes
adb shell dumpsys SurfaceFlinger     # brightness / power profile values
```

Config names to fill (AOSP public names): `config_mainBuiltInDisplayCutout`
(the verbatim cutout path), `config_mainBuiltInDisplayCutoutRectApproximation`,
`config_defaultPeakRefreshRate`, `config_autoBrightnessLevels` +
`config_autoBrightnessLcdBacklightValues` (equal-length arrays),
`config_autoBrightnessBrighteningLightDebounce`,
`config_autoBrightnessDarkeningLightDebounce`,
`config_screenBrightnessSettingMinimum/Maximum/Default`. `device.mk`
hard-errors until this file exists.

### 8. VINTF overlay

Pull the unit's own vendor manifest and adapt it into
`device/lava/lxx521/vintf/framework_compatibility_matrix.xml`:

```bash
adb pull /vendor/etc/vintf/manifest.xml
```

Keep the HAL entries your vendor still serves but that Android 15's default
matrix dropped, mark each `optional="true"`, and wrap them in
`<compatibility-matrix version="2.0" type="framework">`. `BoardConfig.mk`
hard-errors until this file exists. The entries are yours: they describe the
vendor image you extracted.

### 9. Build

```bash
source build/envsetup.sh
lunch lineage_lxx521-userdebug     # or lineage_lxx521-user
mka bacon
```

Products are `boot.img` (kernel + recovery ramdisk, flashed to `boot`),
`dtbo.img`, `vbmeta.img`, `vbmeta_system.img`, `vbmeta_vendor.img`, and the OTA
zip. There is no `recovery.img` and no recovery partition -
`BOARD_USES_RECOVERY_AS_BOOT` is enabled.

### 10. First install (from stock, bootloader unlock)

Back up the stock partitions and per-unit NV data first. Then:

```bash
adb reboot bootloader
fastboot flashing unlock                       # wipes userdata; stock ships locked
fastboot flash boot           out/target/product/lxx521/boot.img
fastboot flash dtbo           out/target/product/lxx521/dtbo.img
fastboot flash vbmeta         out/target/product/lxx521/vbmeta.img         --disable-verity --disable-verification
fastboot flash vbmeta_system  out/target/product/lxx521/vbmeta_system.img  --disable-verity --disable-verification
fastboot flash vbmeta_vendor  out/target/product/lxx521/vbmeta_vendor.img  --disable-verity --disable-verification
fastboot reboot recovery
adb sideload out/target/product/lxx521/lineage-22.*-lxx521.zip
```

Do **not** flash `init_boot` or `vendor_boot`: keep them stock until the stock
kernel-module packaging/location is confirmed (see
[Known limitations](#known-limitations)).

---

## Post-boot verification

Run these on the first boot, in order. Each proves a different layer.

| layer | command | pass condition |
|---|---|---|
| kernel | `adb shell uname -r` | matches your unit's stock kernel (recorded by `tools/bootimg_header.py`) |
| modules | `adb shell lsmod \| wc -l` | loaded modules include `wlan.ko`; exact count is unit/firmware-specific |
| init | `adb shell getprop sys.boot_completed` | `1` |
| graphics | `adb shell getprop ro.hardware.egl` | set (matches your generated `vendor_props.mk`) |
| display | `adb shell dumpsys display \| grep -o 'modeId [0-9]*'` | peak mode present (120 Hz class panel) |
| cutout | `adb shell dumpsys display \| grep -o 'cutoutSpec={[^}]*}'` | matches your overlay's cutout path |
| brightness | `adb shell dumpsys display \| grep -o 'mBrightnessLevelsMap[^}]*}'` | array present |
| audio | `adb shell dumpsys media.audio_flinger \| head -30` | primary output open, no HAL death |
| camera | `adb shell dumpsys media.camera \| head -20` | provider alive, 0 errors |
| Wi-Fi | `adb shell cmd wifi status` | `Wifi is enabled` |
| Bluetooth | `adb shell dumpsys bluetooth_manager \| head -5` | address present, enabled |
| RIL | `adb shell getprop gsm.sim.state` | `READY` (or `PIN_REQUIRED`) |
| sensors | `adb shell dumpsys sensorservice \| head -40` | accel/gyro/light/prox listed |
| GNSS | `adb shell dumpsys location \| grep -i gnss` | provider present |
| fingerprint | `adb shell dumpsys fingerprint` | HAL binder alive |
| thermal | `adb shell dumpsys thermalservice \| head -20` | sensors + throttling levels |
| mtklog dir | `adb shell ls /data/vendor/mtklog` | exists - **if missing, the init.rc import limitation below applies** |
| SELinux | `adb shell dmesg \| grep -c avc` | > 0 and boot still completes (see below) |

---

## Known limitations

- **`init.lxx521.rc` is not imported as placed.** Verified against the
  LineageOS 22.2 `rootdir/init.rc`: the platform imports exactly seven paths
  (`/init.environ.rc`, `/system/etc/init/hw/init.usb.rc`,
  `/init.${ro.hardware}.rc`, `/vendor/etc/init/hw/init.${ro.hardware}.rc`,
  `/system/etc/init/hw/init.usb.configfs.rc`, `/system/etc/init/hw/init.${ro.zygote}.rc`,
  `/system/etc/init/hw/init.boringssl.${ro.zygote}.rc`) and there is no
  wildcard import of `/system/etc/init/*.rc`. The `restorecon_recursive`
  pass and the `/data/vendor/mtklog` mkdir in `rootdir/etc/init.lxx521.rc`
  therefore do not run on a build as-is. The impact is contained only while
  `mtk_hal` stays permissive (denials logged, not blocked); MTK/AEE log
  dumps will not be written. Fix at bring-up: exclude stock
  `vendor/etc/init/hw/init.mt6878.rc` from the blob manifest, carry the
  stock original under a renamed path, and ship a device wrapper at the
  imported path that imports the original plus `init.lxx521.rc`. First-boot
  check: `adb shell ls /data/vendor/mtklog` — missing means the wrapper fix
  is required.
- **SELinux is permissive for one domain.** Stock ships precompiled policy
  (`precompiled_sepolicy` / `vendor_sepolicy.cil`), not sources, so the stock
  per-service MTK domains cannot be rebuilt. MTK services run in permissive
  `mtk_hal`; denials are logged but do not block. This is bring-up state, not
  an end state - split `mtk_hal` per service as denial logs allow.
- **Generated props are a filter, not a curation.** `tools/gen_props.py` keeps
  the prop families the vendor blobs need; the result may contain more or
  fewer keys than a hand-picked list. Cross-check with `getprop` on your unit
  (step 4) before trusting a build.
- **Display overlay and VINTF overlay are manual.** No verified generator
  exists for them; the README steps document the derivation commands. A wrong
  cutout path or a missing FCM entry shows up at boot, not at build time.
- **Blobs are copied, not built as Soong modules.** MTK links against libraries
  whose names also exist in AOSP (`libbase`, `liblog`,
  `libstagefright_bufferpool@2.0.1`). Modules would collide and re-strip ELFs.
  Copy rules keep the vendor image byte-identical to the builder's extraction.
  The toybox applets are the one exception, emitted as `symlinks:`.
- **Overlay is build-time, not an RRO.** Cutout, peak refresh and brightness
  curve must be in `framework-res` before first boot, so they live in
  `overlay/.../config.xml` via `DEVICE_PACKAGE_OVERLAYS` in `device.mk`.
- **AVB uses the AOSP test key.** The device boots only with
  `--disable-verification` on the vbmeta images. Restoring verified boot and
  signed OTA requires the vendor's release key, which is not distributable.
- **`system_dlkm` is not built.** The stock fstab mounts it, but it is not in
  the `lxx521_dynamic` group; `tools/gen_fstab.py` comments those lines out.
  This is separate from the unresolved kernel-module packaging below.
- **Kernel modules are not packaged by this tree.** The payload and its
  location (vendor_dlkm vs init_boot/vendor_boot) are firmware-specific and
  unconfirmed. `BoardConfig.mk` declares `vendor_dlkm`/`odm_dlkm` and the
  generated fstab mounts them, but no module source is wired in. Confirm the
  payload from the stock dump and wire it into the build before release.
- **Kernel ABI pinning.** In prebuilt mode the stock GKI `Image` must match the
  stock modules' vermagic and `CONFIG_MODVERSIONS` CRCs; replacing the kernel
  without matching MTK modules breaks Wi-Fi/BT/GNSS and other HALs. Mode B
  also requires matching vermagic/CRCs.
- **No NFC hardware** on this device (verify on your unit).

---

## Troubleshooting

| symptom | cause | fix |
|---|---|---|
| `$(error Missing board/device_identity.mk)` at lunch | step 1 not run | write it from `getprop` on your unit |
| `$(error Missing board/fstab.mt6878)` at lunch | step 4 not run | `tools/gen_fstab.py --dump ~/lxx521-dump` |
| `$(error Missing vendor_props.mk)` at lunch | step 4 not run | `tools/gen_props.py --dump ~/lxx521-dump --system` |
| `$(error Missing ... overlay ... config.xml)` at lunch | step 7 not run | regenerate from `dumpsys display` |
| `$(error Missing ... framework_compatibility_matrix.xml)` at lunch | step 8 not run | regenerate from the unit's manifest |
| `$(error ... partition_sizes.mk is missing)` at lunch | step 2 not run | `tools/gpt_sizes.py --printgpt gpt.txt` or `--scatter` |
| `Missing prebuilt kernel` at lunch | step 6 not run | `tools/bootimg_header.py --image boot.img --extract kernel/prebuilt` |
| `Missing prebuilt DTBO` at lunch | step 6 not run | `adb exec-out dd if=/dev/block/by-name/dtbo_a of=kernel/prebuilt/dtbo.img` |
| `vendor/lava/lxx521/lxx521-vendor.mk: No such file` | step 5 not run | `./extract-files.sh -s ~/lxx521-dump` |
| boots to logo, then black | `ro.hardware.egl` missing or EGL blobs absent | `getprop ro.hardware.egl` must match your generated `vendor_props.mk`; re-run extraction |
| `dm-verity` / `avb` failure at boot | vbmeta flashed without the flags | re-flash with `--disable-verity --disable-verification` |
| `Failed to load module wlan.ko` | kernel is not the stock kernel | use the stock `Image`; vermagic is pinned |
| SurfaceFlinger `eglInitialize failed` | Mali EGL libs / config props missing | check the EGL blobs in your extraction, then the `ro.vendor.arm.egl.*` props in `vendor_props.mk` |
| camera provider dies | camera HAL server not started | `adb shell ps -A \| grep -i camera`; check its `.rc` was copied and labelled (generated `stock/file_contexts`) |
| no Wi-Fi, BT fine | connsys firmware or `nvram` missing | check `vendor/firmware/`, `vendor/etc/wifi/nvram/` |
| boot hangs at first-stage mount | `system_dlkm` entry re-enabled | keep the gen_fstab output as generated (lines commented) |
| `/data` will not mount | fstab metadata-encryption mismatch | compare `board/fstab.mt6878` with your unit's stock table |
| `avc: denied` flood, boot ok | permissive `mtk_hal` doing its job | expected; split the domain per HAL |
| duplicate `PRODUCT_COPY_FILES` on a permissions XML | AOSP copy plus stock `.prebuilt.xml` | this tree copies none - check for a local edit |
| `/data/vendor/mtklog` missing after boot, AEE dumps never written | Lineage 22.2 init.rc does not import `/system/etc/init/*.rc` | apply the vendor-wrapper fix in Known limitations; re-check `ls /data/vendor/mtklog` |
| policy build error "duplicate entry" on a file_contexts key | generated `stock/file_contexts` overlaps the shipped generic patterns | regenerate with `tools/gen_manifest.py` (it skips shipped-pattern matches); if it persists, remove the duplicate line |

---

## Validation status

### Audit pass 2026-12-19/20 (pre-remediation)

Static + functional checks on a Windows host (no LineageOS checkout available):
Python AST parse OK; XML well-formed; `bash -n` OK; manifest counts and
defconfig claims verified at the time (those files have since been removed by
the remediation); `bootimg_header.py` validated against real stock v4
`boot.img`/`vendor_boot.img` images (header v4 parse, kernel extraction offset
alignment, `--check` round-trip, bad-image error path); `gpt_sizes.py`
fixture-tested end to end.

### Remediation pass 2026-12-20 (this state)

- Removed every stock-derived data file (see [Provenance posture](#provenance-posture-remediation-2026-12-20));
  replaced each with a local generator or a documented manual step.
- New tools `tools/gen_manifest.py`, `tools/gen_fstab.py`, `tools/gen_props.py`:
  fixture-tested (classification rules, symlink/applet detection, exclusion
  categories, sepolicy label heuristics, fstab system_dlkm transformation,
  prop filtering/dedup/whitespace rules).
- End-to-end fixture flow re-tested: dump -> `gen_manifest.py` ->
  `extract-files.sh` -> `gen_vendor_makefiles.py` (copy-rule count, namespace,
  toybox symlinks) with the new `board/toybox-applets.txt` path.
- All hard checks (`device_identity.mk`, `board/fstab.mt6878`,
  `vendor_props.mk`, overlay, VINTF, partition sizes, `Image`, `dtbo.img`)
  reviewed for parse-time firing order; **make-level execution of the checks
  is untested** (no build tree on the audit host).
- `bash -n` and Python AST re-run on every touched script/tool.

**Not verified here:**

- No full `lunch` / `mka bacon` build was run (no LineageOS/AOSP checkout,
  firmware dump or vendor blobs on the audit host).
- No extraction, generation or flash was run against real stock firmware on
  this host beyond the boot-image tests above; `Image`, `dtbo.img`, partition
  sizes and all generated inputs must be produced on the build host.
- No image has been flashed or booted. First build, first flash and first boot
  remain to be tested on hardware.
- The kernel-module payload/partition is still unconfirmed.
- Hardware claims (panel, radio, camera/security HAL versions, module count)
  are derivation instructions, not recorded values - verify on your unit.

---

## Provenance and remediation

- **No `LICENSE` file is included and no license or copyright grant is
  asserted.** Add a license only after confirming the copyright holder and
  intended grant.
- The remediated tree contains **original work only**: build logic, tooling,
  policy design, rc actions, documentation. It contains no stock firmware
  bytes, no stock configuration transcriptions, and no stock-identified build
  values.
- **Judgment calls (kept, with reasons):**
  - Public platform/product names: MT6878, Dimensity 7300, Mali-G615 -
    public marketing/spec vocabulary, not stock-build data.
  - MTK interface/naming conventions in the shipped generic sepolicy patterns
    (`vendor.mediatek.hardware.*`, `arm.mali.platform-service.mediatek*`,
    `mt6878` dir) and the MTK-prefix helper heuristics in `gen_manifest.py` -
    public convention vocabulary; the generator detects what is actually
    present in each builder's own extraction.
  - MTK platform mount-point names in `init.lxx521.rc`
    (`/mnt/vendor/persist|nvdata|nvcfg|protect_f|protect_s`) and
    `/data/vendor/mtklog` - platform-standard paths required by the original
    rc actions; they appear across public MTK kernel sources.
  - Tree/product naming (`device/lava/lxx521`, product IDs `lineage_lxx521` /
    `lxx521`) - nominative identification of the operator's own device; the
    repository name is fixed.
  - Telephony config values in `device.mk` (`dsds`, `default_network=26`) -
    standard configuration for a dual-SIM MTK phone; flagged for
    verification against your unit.
  - AOSP public config names in the README overlay guidance - public
    framework vocabulary.
- **Remaining uncertainties:**
  - Whether the vendor publishes the fstab template or mt6878 kernel config
    publicly - unverified; the generators make it moot for redistribution.
  - The generation flow moves the exposure question to the builder's extraction
    rights: the repo ships no stock bytes, but building still requires the
    builder to legally unpack their own firmware. That is the norm for port
    trees; it is not a grant.
  - Firmware EULA/ToS exposure for extraction and for publishing derived
    values is a contractual question this tree does not opine on.
  - The manifest is now generated per builder, so no per-name audit of a fixed
    stock listing applies; the exclusion categories in `gen_manifest.py`
    encode generic Android build knowledge (build.prop/selinux/fstab are
    regenerated or supplied locally).
- Obtain firmware and blobs from a source you are legally entitled to use; do
  not redistribute proprietary binaries without permission. Lava, MediaTek and
  LineageOS names are those of their respective owners.
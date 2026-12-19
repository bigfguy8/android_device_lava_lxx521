# LineageOS 22.x device tree - Lava Play Ultra 5G (`lxx521`)

Device tree for the **Lava Play Ultra 5G** (`LXX521` / `lxx521`), MediaTek MT6878
(Dimensity 7300), targeting **LineageOS 22.x (Android 15, API 35)**.

> **Status:** bring-up tree. The source tree and helpers have been syntax-checked
> and functionally tested on synthetic fixtures (2026-12-19/20 audit pass), but
> this tree has **not been built or flashed end-to-end** in its current state.
> See [Validation status](#validation-status) and
> [Known limitations](#known-limitations).

**Evidence labels:** `repo-checked` means the value is recorded in files in this
tree. `local stock-device inspection` means the value was read only from the
local stock LXX521 device/firmware dump during bring-up; it is not stored in
this repository and must be re-verified against your own unit and firmware.

Stock build identity reported by local stock-device inspection:

```
ro.build.fingerprint   LAVA/LXX521/LXX521:15/AP3A.240905.015.A2/260810:user/release-keys
ro.build.version.sdk   35
ro.vendor.api_level    34
ro.product.board       k6878v1_64
ro.hardware            mt6878
ro.product.cpu.abilist arm64-v8a
ro.zygote              zygote64
uname                  6.1.115-android14-11-g6b18f0b574ab-ab12901745
```

---

## Device compatibility

| item | value | evidence |
|---|---|---|
| device | Lava Play Ultra 5G, model LXX521 (`lxx521`) | repo-checked (`AndroidProducts.mk`, `lineage_lxx521.mk`) |
| SoC / GPU | MediaTek MT6878 (Dimensity 7300) / Mali-G615 | repo-checked (`BoardConfig.mk`) |
| CPU / ABI | 4x Cortex-A78 + 4x Cortex-A55; arm64-v8a only (64-bit userspace) | repo-checked ABI/arch (`BoardConfig.mk`: `arm64`, `cortex-a78`, 64-bit); the 4x+4x core count is local stock-device inspection |
| RAM | 6 GB (stock does not enable low-RAM mode) | local stock-device inspection |
| target | LineageOS 22.x (Android 15, API 35) | repo-checked (`BoardConfig.mk`, `lineage_lxx521.mk`) |
| stock build | `LAVA/LXX521/LXX521:15/AP3A.240905.015.A2/260810:user/release-keys` | local stock-device inspection (recorded in tree comments only) |
| stock kernel | GKI `6.1.115-android14-11-g6b18f0b574ab-ab12901745` | local stock-device inspection (`kernel/lxx521_defconfig` is a reference copy) |
| vendor / Treble | stock vendor is `ro.vendor.api_level=34`, stock vendor manifest `version="7.0" target-level="8"` | local stock-device inspection; this repository holds only a framework compatibility overlay, not the vendor manifest |
| partitions | A/B, dynamic `super`, UFS `112b0000.ufshci`; no dedicated recovery partition | local stock-device inspection (`BOARD_USES_RECOVERY_AS_BOOT := true` is repo-checked in `BoardConfig.mk`) |
| radios | MT6886 connsys (Wi-Fi 6 + BT 5.3), GNSS, DSDS modem; **no NFC** | local stock-device inspection |
| camera / security | camera HIDL provider 2.6 + `camerahalserver`; keymint 3.0 + gatekeeper on trustkernel; secure element 1.2 | local stock-device inspection; not every HAL listed here is declared in the VINTF overlay (see below) |

### Why Android 15 and not Android 14

The stock vendor manifest observed through local stock-device inspection (not
included in this repository) is `<manifest version="7.0" target-level="8">`.
FCM level 8 **is** the Android 15 compatibility matrix; an Android 14 framework
only ships FCM 7 and rejects that manifest. The stock vendor targets
`ro.vendor.api_level=34` while the system is API 35 - one Treble level behind the
system is the supported combination here.

`vintf/framework_compatibility_matrix.xml` is a **framework compatibility
overlay**, not a vendor manifest: it carries 42 HIDL/AIDL `<hal>` entries, all
marked `optional="true"`, to re-allow versions Android 15 dropped. It is not a
complete HAL inventory for the claims in this README. For example, it has no
`android.hardware.camera.provider`, keymint, or gatekeeper/trustkernel entry,
and its `android.hardware.secure_element` entry is AIDL version `1`. The
camera/security versions above therefore remain device-observed claims to
verify on real hardware.

### Hardware details and evidence

| block | observed value | evidence |
|---|---|---|
| Display | 1080x2400, 480 dpi, modes `{1:120 Hz default} {2:60 Hz}`, HDR `[2,3,4]`, 1000 nits | resolution/HDR/nits: local stock-device inspection; `system.prop` carries `ro.sf.lcd_density=480`; `config.xml` carries the 120 Hz peak and brightness curve |
| Cutout | circle r=38 at (0,58); `cutoutSpec = M 38,58 A 38,38 0 0 1 0,96 ...`, top inset 104 px | repo-checked in `overlay/.../config.xml` (values originally read from the stock display dump) |
| Storage | UFS `112b0000.ufshci`; `super`, `metadata`, A/B `boot` / `init_boot` / `vendor_boot` / `dtbo` | local stock-device inspection |
| Kernel | GKI 6.1.115; `CONFIG_ARCH_MEDIATEK=n`; local stock-device inspection reported 210 signed modules under `/vendor/lib/modules` | local stock-device inspection; `kernel/lxx521_defconfig` is a reference copy recording `CONFIG_ARCH_MEDIATEK` unset, `CONFIG_MODVERSIONS=y`, `CONFIG_MODULE_SIG_ALL=y`. The count and packaging location are not derivable or confirmed from this repository; comments conflict (`/vendor/lib/modules` vs `init_boot`/`vendor_boot`), and no `.ko` is carried (see [Known limitations](#known-limitations)) |
| Graphics | `ro.hardware.egl=meow`, `gralloc=common`, `hwcomposer=mtk_common`, `vulkan=mali` | repo-checked (`vendor_props.mk`) |
| Stock `/vendor` distribution | 1,359 lib64 / 608 lib entries (607 manifest blobs + 1 excluded module layout entry) / 328 bin (150 manifest blobs + 178 toybox symlinks) / 81 firmware | repo-checked: derived from `proprietary-files.txt`, `tools/blob-exclusions.txt`, `tools/toybox-applets.txt` |

The roughly 1.1 GB installed-size figure seen during bring-up came from the
local stock dump (local stock-device inspection); payload sizes are not stored
in this repository.

---

## Repository layout

| path | purpose |
|---|---|
| `.gitignore` | excludes generated/prebuilt inputs, images, caches |
| `.gitattributes` | forces LF text in repo and checkout; binary guards for images |
| `BoardConfig.mk` | arch, GKI kernel mode switch, dynamic partitions, AVB, erofs, recovery-as-boot |
| `AndroidProducts.mk` | lunch choices |
| `lineage_lxx521.mk` | product identity (brand/model/name from stock), shipping API 35 |
| `device.mk` | vendor props, generated vendor makefile, overlay, fstab/init copies, DSDS |
| `vendor_props.mk` | 72 props: 66 `ro.hardware.*` / `ro.vendor.*` (4 + 62), 5 `ro.mediatek.*`, 1 `ro.opengles.*` |
| `system.prop` | SurfaceFlinger / display / density props |
| `fstab.mt6878` | stock layout: erofs + ext4 fallback, f2fs `/data`, metadata encryption |
| `rootdir/etc/init.lxx521.rc` | restorecon of the MTK mounts, `/data/vendor/mtklog` |
| `recovery/root/init.recovery.mt6878.rc` | recovery init (`ro.hardware=mt6878`, copied to ramdisk root) |
| `sepolicy/vendor/` | permissive `mtk_hal` domain + MTK file/service contexts |
| `overlay/frameworks/base/core/res/res/values/config.xml` | cutout path, 120 Hz peak, stock brightness curve |
| `vintf/framework_compatibility_matrix.xml` | 42-entry framework overlay from stock manifest, all `optional="true"`; overlay only, not a complete HAL inventory |
| `proprietary-files.txt` | **2863** blob paths from stock `/vendor` |
| `kernel/lxx521_defconfig` | reference copy of the stock GKI config (not used in prebuilt mode A) |
| `kernel/prebuilt/` | destination for stock `Image` and `dtbo.img` (not committed) |
| `board/kernel_cmdline.txt` | stock cmdline placeholder; refreshed by `tools/bootimg_header.py` |
| `tools/gpt_sizes.py` | GPT / scatter -> `board/partition_sizes.mk` |
| `tools/bootimg_header.py` | boot header v0-v4 parser -> kernel + cmdline |
| `tools/gen_vendor_makefiles.py` | blob tree -> `lxx521-vendor.mk` + `Android.bp` |
| `tools/build_stock_dump.sh` | stock `super.img` -> per-partition dump directory |
| `tools/blob-exclusions.txt` | 20 stock entries not carried as blobs, with reasons (19 build-regenerated + 1 module layout entry) |
| `tools/toybox-applets.txt` | 178 `toybox_vendor` symlink applets |
| `extract-files.sh` | stock dump -> `vendor/lava/lxx521/proprietary` |

Stock `/vendor` accounting: **3061 entries = 2863 manifest blobs + 20 exclusions (19 build-regenerated + 1 module layout entry) + 178 toybox applet symlinks**.

---

## What is not included

- **Stock firmware package** (`super.img`, `boot.img`, vendor images, scatter, etc.).
- **Proprietary vendor blobs** listed in `proprietary-files.txt` (2863 paths).
- **Generated/prebuilt artifacts:** `kernel/prebuilt/Image`, `kernel/prebuilt/dtbo.img`,
  `board/partition_sizes.mk`, `vendor/lava/lxx521/lxx521-vendor.mk`,
  `vendor/lava/lxx521/Android.bp`.
- **Stock kernel-module payload and `init_boot.img` / `vendor_boot.img`** - the
  images stay stock and are not built or flashed by this tree. This repository
  does not package `.ko` files; the reported 210-module payload and whether it
  lives in `/vendor/lib/modules` (`vendor_dlkm`) or in `init_boot`/`vendor_boot`
  are unconfirmed (see [Known limitations](#known-limitations)).
- **Local probe dumps, duplicate output trees, archives, and internal working notes.**
- **A license file or copyright grant.** No `LICENSE` file is included yet; see
  [Licensing and attribution](#licensing-and-attribution).

---

## Prerequisites

- A Linux build host with a working **LineageOS 22.x / Android 15** source tree
  (`repo init -u https://github.com/LineageOS/android.git -b lineage-22.2`,
  `repo sync -c -j8`) and the packages required by the LineageOS build guide.
- This repository checked out at `device/lava/lxx521`.
- A writable `vendor/lava/lxx521` staging path for generated blobs/makefiles.
- **Python 3.8+** for `tools/*.py` (standard library only).
- `adb` and `fastboot` for device work and flashing.
- A legally obtained stock firmware package for the LXX521 build
  `LAVA/LXX521/LXX521:15/AP3A.240905.015.A2/260810:user/release-keys`
  (contains `super.img` and/or partition images; exact hashes vary by package).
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

Run these commands from the root of the LineageOS/AOSP checkout.

### 0. Place the tree

```bash
mkdir -p device/lava vendor/lava
git clone <this-repository-url> device/lava/lxx521
mkdir -p vendor/lava/lxx521
```

`lunch` will stop with an explicit error until steps 1 and 3 below have been
completed; this is deliberate.

### 1. Generate partition sizes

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

### 2. Unpack the stock firmware and extract blobs

`/vendor` is permission-restricted on the stock user build, so the blobs come
from unpacked firmware images, not `adb pull`.

```bash
device/lava/lxx521/tools/build_stock_dump.sh \
    --firmware <firmware-package-dir> \
    --out ~/lxx521-dump

device/lava/lxx521/extract-files.sh -s ~/lxx521-dump
```

This copies the 2863 manifest blobs under `vendor/lava/lxx521/proprietary/`
and regenerates `vendor/lava/lxx521/lxx521-vendor.mk` and
`vendor/lava/lxx521/Android.bp`. Verify only:

```bash
device/lava/lxx521/extract-files.sh -s ~/lxx521-dump --check
```

Missing blobs are fatal; do not build with a partial extraction. Kernel modules
are not extracted or installed by these steps; `proprietary-files.txt` has no
`.ko` entries. Confirm the stock module payload and partition before building or
flashing (see [Known limitations](#known-limitations)).

### 3. Extract the stock kernel, cmdline, and DTBO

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

The stock boot header is v4 with an empty cmdline field; MTK passes boot
parameters through the DTB chosen node and bootloader. The header parser
records the real geometry and payload SHA-256 in `board/kernel_cmdline.txt`.

Optional kernel mode B (source build): place a matching `kernel/mediatek/mt6878`
source tree (with `arch/arm64/Makefile`) in the checkout and copy the reference
config:

```bash
mkdir -p kernel/mediatek/mt6878/arch/arm64/configs
cp device/lava/lxx521/kernel/lxx521_defconfig \
   kernel/mediatek/mt6878/arch/arm64/configs/lxx521_defconfig
```

Mode A (prebuilt stock `Image`, the default) never reads the defconfig. Mode B
only works if module vermagic and `CONFIG_MODVERSIONS` CRCs match the stock
modules; stock has `MODVERSIONS=y`, `MODULE_SIG_ALL=y`, `MODULE_SIG_FORCE` off.

### 4. Build

```bash
source build/envsetup.sh
lunch lineage_lxx521-userdebug     # or lineage_lxx521-user
mka bacon
```

Products are `boot.img` (kernel + recovery ramdisk, flashed to `boot`),
`dtbo.img`, `vbmeta.img`, `vbmeta_system.img`, `vbmeta_vendor.img`, and the OTA
zip. There is no `recovery.img` and no recovery partition -
`BOARD_USES_RECOVERY_AS_BOOT` is enabled.

### 5. First install (from stock, bootloader unlock)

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
| kernel | `adb shell uname -r` | `6.1.115-android14-11-g6b18f0b574ab` |
| modules | `adb shell lsmod \| wc -l` | loaded modules include `wlan.ko`; exact count is not repo-verified |
| init | `adb shell getprop sys.boot_completed` | `1` |
| graphics | `adb shell getprop ro.hardware.egl` | `meow` |
| display | `adb shell dumpsys display \| grep -o 'modeId [0-9]*'` | `modeId 1` (120 Hz default) |
| cutout | `adb shell dumpsys display \| grep -o 'cutoutSpec={[^}]*}'` | the r=38 spec |
| brightness | `adb shell dumpsys display \| grep -o 'mBrightnessLevelsMap[^}]*}'` | 18 points, first `0.027559` |
| audio | `adb shell dumpsys media.audio_flinger \| head -30` | primary output open, no HAL death |
| camera | `adb shell dumpsys media.camera \| head -20` | provider 2.6, 0 errors |
| Wi-Fi | `adb shell cmd wifi status` | `Wifi is enabled` |
| Bluetooth | `adb shell dumpsys bluetooth_manager \| head -5` | address present, enabled |
| RIL | `adb shell getprop gsm.sim.state` | `READY` (or `PIN_REQUIRED`) |
| sensors | `adb shell dumpsys sensorservice \| head -40` | accel/gyro/light/prox listed |
| GNSS | `adb shell dumpsys location \| grep -i gnss` | provider present |
| fingerprint | `adb shell dumpsys fingerprint` | HAL binder alive |
| thermal | `adb shell dumpsys thermalservice \| head -20` | sensors + throttling levels |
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
  (`precompiled_sepolicy` / `vendor_sepolicy.cil`), not sources, so the ~40 MTK
  domains cannot be rebuilt. MTK services run in permissive `mtk_hal`; denials
  are logged but do not block. This is bring-up state, not an end state - split
  `mtk_hal` per service as denial logs allow. `tools/blob-exclusions.txt` lists
  the policy files not carried.
- **Blobs are copied, not built as Soong modules.** MTK links against libraries
  whose names also exist in AOSP (`libbase`, `liblog`,
  `libstagefright_bufferpool@2.0.1`). Modules would collide and re-strip ELFs.
  Copy rules keep the vendor image byte-identical to stock. The 178 toybox
  applets are the one exception, emitted as `symlinks:`.
- **Overlay is build-time, not an RRO.** Cutout, peak refresh and brightness
  curve must be in `framework-res` before first boot, so they live in
  `overlay/.../config.xml` via `DEVICE_PACKAGE_OVERLAYS` in `device.mk`.
- **AVB uses the AOSP test key.** The device boots only with
  `--disable-verification` on the vbmeta images. Restoring verified boot and
  signed OTA requires Lava's release key, which is not distributable.
- **`system_dlkm` is not built.** The stock fstab mounts it, but it is not in the
  `lxx521_dynamic` group; the two test lines are commented out in `fstab.mt6878`.
  This is separate from the unresolved kernel-module packaging below.
- **Kernel modules are not packaged by this tree.** `proprietary-files.txt` has
  no `.ko` entries; `extract-files.sh` copies only manifest paths under `vendor/`
  and `tools/gen_vendor_makefiles.py` maps only `vendor/`, `system/`,
  `system_ext/`, `product/`, and `odm/` with no kernel-module install rules.
  `BoardConfig.mk` declares `vendor_dlkm`/`odm_dlkm` and `fstab.mt6878` mounts
  them, but the stock `vendor_dlkm`/`odm_dlkm` trees are not consumed by
  extraction or makefile generation. Local stock-device inspection reported 210
  MTK modules, but repository comments conflict on `/vendor/lib/modules` versus
  `init_boot`/`vendor_boot`. Confirm the payload/location from the stock dump
  and wire it into the build before release. The non-blob `vendor/lib/modules`
  entry is excluded in `tools/blob-exclusions.txt`.
- **Kernel ABI pinning.** In prebuilt mode the stock GKI 6.1.115 `Image` must
  match the stock modules' vermagic and `CONFIG_MODVERSIONS` CRCs; replacing the
  kernel without matching MTK modules breaks Wi-Fi/BT/GNSS and other HALs. Mode B
  also requires matching vermagic/CRCs. The module packaging gap above must be
  resolved before first boot.
- **No NFC hardware** on this device (local stock-device inspection).

---

## Troubleshooting

| symptom | cause | fix |
|---|---|---|
| `$(error ... partition_sizes.mk is missing)` at lunch | step 1 not run | `tools/gpt_sizes.py --printgpt gpt.txt` or `--scatter` |
| `Missing prebuilt kernel` at lunch | step 3 not run | `tools/bootimg_header.py --image boot.img --extract kernel/prebuilt` |
| `vendor/lava/lxx521/lxx521-vendor.mk: No such file` | step 2 not run | `./extract-files.sh -s ~/lxx521-dump` |
| boots to logo, then black | `ro.hardware.egl` missing or EGL blobs absent | `getprop ro.hardware.egl` must be `meow`; re-run extraction |
| `dm-verity` / `avb` failure at boot | vbmeta flashed without the flags | re-flash with `--disable-verity --disable-verification` |
| `Failed to load module wlan.ko` | kernel is not the stock kernel | use the stock `Image`; vermagic is pinned |
| SurfaceFlinger `eglInitialize failed` | `libGLES_mali.so` / EGL configs missing | check `vendor/lib64/egl/mt6878`, then `ro.vendor.arm.egl.*` |
| camera provider dies | `camerahalserver` not started | `adb shell ps -A \| grep camerahalserver`; check its `.rc` was copied |
| no Wi-Fi, BT fine | `connsys` firmware or `nvram` missing | check `vendor/firmware/`, `vendor/etc/wifi/nvram/` |
| boot hangs at first-stage mount | `system_dlkm` entry re-enabled | keep those two fstab lines commented |
| `/data` will not mount | fstab metadata-encryption mismatch | compare with stock `fstab.mt6878` |
| `avc: denied` flood, boot ok | permissive `mtk_hal` doing its job | expected; split the domain per HAL |
| duplicate `PRODUCT_COPY_FILES` on a permissions XML | AOSP copy plus stock `.prebuilt.xml` | this tree copies none - check for a local edit |
| `/data/vendor/mtklog` missing after boot, AEE dumps never written | Lineage 22.2 init.rc does not import `/system/etc/init/*.rc` | apply the vendor-wrapper fix in Known limitations; re-check `ls /data/vendor/mtklog` |

---

## Validation status

Checked during the cleanup and module/provenance audit (read-only/static checks on a Windows host):

- `proprietary-files.txt`: **2863 unique valid blob paths**, 8 leaked probe-error
  lines removed, 0 malformed entries; accounting: 2,863 blobs + 19
  build-regenerated exclusions + 1 module layout entry + 178 toybox applets =
  3,061 stock entries.
- Module packaging trace: `proprietary-files.txt` has no `.ko` entries and no
  `vendor/lib/modules/` descendants; the non-blob `vendor/lib/modules` line was
  removed from the manifest and recorded in `tools/blob-exclusions.txt`.
  `extract-files.sh` reads only manifest entries under `vendor/`;
  `tools/gen_vendor_makefiles.py` maps only `vendor/`, `system/`,
  `system_ext/`, `product/`, and `odm/` and has no kernel-module install rules.
- Both XML files under `overlay/` and `vintf/` parse as well-formed XML.
- `tools/*.py`: Python AST parse OK; `--help` runs for all three tools.
- `extract-files.sh` and `tools/build_stock_dump.sh`: `bash -n` syntax check OK.
- The source tree, manifest and counts were verified against the available
  local audit copy; generated artifacts were not copied into this repository.

### Audit pass 2026-12-19/20 (this clean-up)

Run on a Windows host against the committed tree; no LineageOS checkout,
firmware dump or vendor blobs available.

- Line endings: all 26 tracked text files were CRLF in the working tree, and
  five files (`fstab.mt6878`, `kernel/lxx521_defconfig`,
  `tools/toybox-applets.txt`, `vendor_props.mk`,
  `vintf/framework_compatibility_matrix.xml`) carried CRLF blobs in the git
  index itself. All normalized to LF; `.gitattributes` added
  (`* text=auto eol=lf` plus binary guards); index renormalized. CRLF here
  is not cosmetic: on a Linux checkout `extract-files.sh`'s shebang and
  every manifest path would carry `\r`.
- `BoardConfig.mk`: parse-time error for a missing `kernel/prebuilt/dtbo.img`,
  symmetric with the existing `Image` check (dtbo is required in both kernel
  modes).
- `fstab.mt6878`: comment named `BOARD_LXX521_DYNAMIC`; the variable the
  build reads is `BOARD_LXX521_DYNAMIC_PARTITION_LIST`. Fixed.
- `tools/build_stock_dump.sh`: `lpunpack` stderr was swallowed
  (`2>/dev/null`); a truncated super or unsupported flag read as "super has
  no \<part\>" and only surfaced later as an empty dump. Errors now print.
- `extract-files.sh` / `build_stock_dump.sh`: value-taking flags validate
  their argument (`-s` alone used to die silently inside `shift 2` under
  `set -e`).
- Functional tests, 35/35 passed (synthetic fixtures):
  - `gen_vendor_makefiles.py` over the full 2863-entry manifest: generates
    `lxx521-vendor.mk` (2862 copy rules, namespace, toybox package) and
    `Android.bp` (178 toybox symlinks, balanced braces); `--check` passes
    when complete and fails on a single removed blob.
  - `extract-files.sh` (bash, 40-entry fixture): extracts 40/40, regenerates
    the makefiles, `--check` passes, a removed dump file is fatal and named.
  - `bootimg_header.py` against the real stock images kept from earlier
    bring-up (`boot.img` sha256 `433b8d88…`, `vendor_boot.img`): boot.img
    parses as header v4 (kernel 16498955 bytes @ 4096, empty cmdline,
    header_size 1584, signature_size 0); extraction verified by
    payload-string offset alignment (kernel version strings land at exactly
    file offset minus 4096); vendor_boot parses; `--check` round-trips; a
    non-boot image exits 1 with a named error.
  - `gpt_sizes.py`: `--printgpt` fixture produces all six size variables
    with correct super/group sizes; `--list` works; a dump without `super`
    is fatal.
- Static checks re-run: Python AST parse OK (3 tools); both XML files
  well-formed; `bash -n` OK on both shell scripts; manifest = 2863 unique
  valid `vendor/` paths, no `.ko`, no duplicates; 178 unique toybox
  applets; defconfig claims confirmed (`CONFIG_MODVERSIONS=y`,
  `CONFIG_MODULE_SIG_ALL=y`; `CONFIG_MODULE_SIG_FORCE` and
  `CONFIG_ARCH_MEDIATEK` absent); index modes verified (5 files 100755,
  rest 100644).
- `init.lxx521.rc` import question settled against LineageOS 22.2 source —
  see the first Known limitation.

**Not verified here:**

- No full `lunch` / `mka bacon` build was run (this host has no LineageOS/AOSP
  checkout, firmware dump, or vendor blobs).
- No extraction was run end-to-end; `Image`, `dtbo.img`, partition sizes and
  generated vendor makefiles must be produced on the build host.
- No image has been flashed or booted. First build, first flash and first boot
  remain to be tested on hardware.
- No stock firmware dump was available here, so the actual kernel-module
  payload/partition was not confirmed (local stock-device inspection reported
  210 modules under `/vendor/lib/modules`, while other comments mention
  `init_boot`/`vendor_boot`).
- Hardware claims labelled `local stock-device inspection` (RAM, radio/connsys
  details, camera/security HAL versions, 210-module count and location, UFS
  address, display/HDR/nits, installed-size figure) were not re-tested against
  hardware or firmware here. The VINTF overlay was checked as XML only (42
  entries, all `optional="true"`), not for runtime Treble compatibility.

---

## Licensing and attribution

- **No `LICENSE` file has been added to this repository, and no license or
  copyright grant is asserted by this review.** Add a license only after
  confirming the copyright holder and intended grant.
- This tree **does not include** Lava/MediaTek firmware, vendor blobs, prebuilt
  `Image`/`dtbo.img`, kernel modules, or generated vendor artifacts. Obtain
  firmware and blobs from a source you are legally entitled to use; do not
  redistribute proprietary binaries without permission.
- This work targets LineageOS 22.x and relies on the LineageOS build system.
  Lava, MediaTek and LineageOS names are those of their respective owners.

### Stock-derived material (provenance review)

These files contain or reproduce material observed from the local stock LXX521
build/firmware; confirm the right to redistribute them before publishing:

- `fstab.mt6878` - transcribed from stock `/vendor/etc/fstab.mt6878` (the
  `system_dlkm` mount lines are commented out).
- `kernel/lxx521_defconfig` - reference copy of the stock GKI configuration.
- `overlay/frameworks/base/core/res/res/values/config.xml` - display values and
  the stock `cutoutSpec` reproduced from stock inspection; `cutoutSpec` is
  intended verbatim.
- `vintf/framework_compatibility_matrix.xml` - generated from the stock vendor
  manifest (42 optional HAL entries).
- `vendor_props.mk`, `system.prop`, `lineage_lxx521.mk` - property and product
  identity values read from the stock build.
- `proprietary-files.txt`, `tools/blob-exclusions.txt`,
  `tools/toybox-applets.txt` - derived from stock `/vendor` listings.
- `BoardConfig.mk`, `device.mk`, `README.md` and comments in other files -
  include stock build identity and observed hardware/build facts.

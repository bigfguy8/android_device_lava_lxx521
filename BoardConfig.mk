#
# BoardConfig.mk - Lava Play Ultra 5G (LXX521), MediaTek MT6878 / Dimensity 7300
#
# Target: LineageOS 22.x (Android 15, API 35).
#
# Why 22.x and not 21.x: the stock vendor manifest on this platform targets
# FCM level 8 (the Android 15 compatibility matrix). An Android 14 framework
# only provides FCM 7 and rejects that manifest. The stock system is API 35
# while ro.vendor.api_level is 34, i.e. the vendor image is one Treble level
# behind the system, which is the supported combination (verify both on your
# unit).
#
# NO STOCK-DERIVED DATA LIVES IN THIS TREE. Every device-specific input is
# generated locally by the builder from their own firmware dump or unit, and
# hard-errors at lunch until it exists:
#
#   board/partition_sizes.mk    tools/gpt_sizes.py      (GPT / scatter)
#   board/fstab.mt6878          tools/gen_fstab.py      (stock dump)
#   board/device_identity.mk    hand-written            (getprop on the unit)
#   kernel/prebuilt/Image       tools/bootimg_header.py (stock boot.img)
#   kernel/prebuilt/dtbo.img    dumped from the device
#   board/kernel_cmdline.txt    tools/bootimg_header.py (stock boot.img)
#   vendor_props.mk             tools/gen_props.py      (stock dump)
#   system.prop                 tools/gen_props.py --system
#   proprietary-files.txt       tools/gen_manifest.py   (stock dump)
#   board/toybox-applets.txt    tools/gen_manifest.py   (stock dump)
#   overlay/.../config.xml      manual, from dumpsys    (README)
#   vintf/...matrix.xml         manual, from the unit   (README)
#
# See README "Build instructions" for the full flow.
#

DEVICE_PATH := device/lava/lxx521

# ----------------------------------------------------------------- architecture
# 64-bit only userspace on this platform (stock abilist arm64-v8a, zygote64;
# verify on your unit). MT6878 = 4x Cortex-A78 + 4x Cortex-A55 (public
# Dimensity 7300 spec; ro.product.board on your unit names the board variant).
TARGET_ARCH := arm64
TARGET_ARCH_VARIANT := armv8-2a
TARGET_CPU_ABI := arm64-v8a
TARGET_CPU_VARIANT := generic
TARGET_CPU_VARIANT_RUNTIME := cortex-a78
TARGET_USES_64_BIT_BINDER := true
TARGET_SUPPORTS_64_BIT_APPS := true
TARGET_SUPPORTS_32_BIT_APPS := false
TARGET_IS_64_BIT := true

TARGET_NO_BOOTLOADER := true
TARGET_NO_RADIOIMAGE := true
# TARGET_OTA_ASSERT_DEVICE lives in board/device_identity.mk (stock-derived
# ro.product.device value, supplied locally by the builder).

# ----------------------------------------------------------------- platform
TARGET_BOARD_PLATFORM := mt6878
TARGET_BOOTLOADER_BOARD_NAME := mt6878
TARGET_BOARD_PLATFORM_GPU := mali-g615

# ----------------------------------------------------------------- kernel
# The stock kernel is GKI and /proc/config.gz reports CONFIG_ARCH_MEDIATEK=n:
# every MTK driver is a signed vendor module. The exact kernel version, the
# module payload and its location are firmware-specific and are NOT recorded
# in this tree - read them from your unit (uname -r, lsmod, the stock dump)
# before choosing a mode.
#
# Two build modes are supported:
#
#   A. prebuilt GKI kernel + stock modules (default, no source needed)
#   B. build kernel/mediatek/mt6878 from source when a matching kernel source
#      drop is available (e.g. the vendor's GPL publication)
#
# Mode B only works if the module vermagic and CONFIG_MODVERSIONS CRCs match
# the stock modules, otherwise the vendor modules refuse to load. This tree
# ships no defconfig: dump your unit's /proc/config.gz (or take the vendor's
# GPL defconfig) and place it yourself as
# kernel/mediatek/mt6878/arch/arm64/configs/lxx521_defconfig.
TARGET_KERNEL_ARCH := arm64
TARGET_KERNEL_VERSION := 6.1
BOARD_KERNEL_PAGESIZE := 4096
BOARD_KERNEL_IMAGE_NAME := Image
BOARD_BOOT_HEADER_VERSION := 4
BOARD_INIT_BOOT_HEADER_VERSION := 4
# Boot-image geometry below is the MTK/GKI convention; tools/bootimg_header.py
# prints the real geometry of your extracted boot.img - cross-check.
BOARD_KERNEL_BASE := 0x00000000
BOARD_KERNEL_OFFSET := 0x00008000
BOARD_RAMDISK_OFFSET := 0x01000000
BOARD_TAGS_OFFSET := 0x00000100
BOARD_DTB_OFFSET := 0x07b00000

# The stock boot.img cmdline. Comment lines are stripped; an empty value is a
# valid configuration because MTK passes bootopt/bootargs through the DTB chosen
# node and the bootloader. Refresh from the stock image with:
#   tools/bootimg_header.py --image boot.img --out board/kernel_cmdline.txt
# The '#' below is escaped because an unescaped one would start a make comment
# inside the $(shell ...) call.
BOARD_KERNEL_CMDLINE := $(strip $(shell grep -hv '^[[:space:]]*\#' $(DEVICE_PATH)/board/kernel_cmdline.txt 2>/dev/null))

ifneq ($(wildcard kernel/mediatek/mt6878/arch/arm64/Makefile),)
TARGET_KERNEL_SOURCE := kernel/mediatek/mt6878
TARGET_KERNEL_CONFIG := lxx521_defconfig
TARGET_KERNEL_CLANG_COMPILE := true
else
TARGET_PREBUILT_KERNEL := $(DEVICE_PATH)/kernel/prebuilt/Image
ifeq ($(wildcard $(TARGET_PREBUILT_KERNEL)),)
$(error Missing prebuilt kernel $(TARGET_PREBUILT_KERNEL). Build it from the stock boot.img: tools/bootimg_header.py --image boot.img --extract kernel/prebuilt)
endif
endif

# Only dtbo.img is needed: with header v4 the base DTB lives in the bootloader /
# vendor_boot, and the appended overlay set is carried in dtbo.
BOARD_PREBUILT_DTBOIMAGE := $(DEVICE_PATH)/kernel/prebuilt/dtbo.img
# dtbo is required in BOTH kernel modes (mode B builds the Image from source but
# still ships the stock DTBO), so this check is unconditional - symmetric with
# the Image check above, and it fires at lunch instead of deep inside the
# image build with a bare "file not found".
ifeq ($(wildcard $(BOARD_PREBUILT_DTBOIMAGE)),)
$(error Missing prebuilt DTBO $(BOARD_PREBUILT_DTBOIMAGE). Dump it from the stock device: adb exec-out dd if=/dev/block/by-name/dtbo_a of=kernel/prebuilt/dtbo.img)
endif

# ----------------------------------------------------------------- partitions
# Sizes exist only in the GPT. They cannot be read unprivileged from the running
# ROM (/proc/partitions and /sys/class/block/*/size are SELinux-denied to shell),
# so they are generated from the GPT dump that the same bring-up already needs.
LXX521_PARTITION_MK := $(DEVICE_PATH)/board/partition_sizes.mk
ifeq ($(wildcard $(LXX521_PARTITION_MK)),)
$(error $(LXX521_PARTITION_MK) is missing. Generate it with: tools/gpt_sizes.py --printgpt gpt.txt --out $(LXX521_PARTITION_MK))
endif
include $(LXX521_PARTITION_MK)

BOARD_USES_METADATA_PARTITION := true

# Single-device super. Do NOT set BOARD_SUPER_PARTITION_BLOCK_DEVICES here: as
# soon as it is non-empty, build/make switches to the multi-device path and reads
# BOARD_SUPER_PARTITION_<DEVICE>_DEVICE_SIZE instead of BOARD_SUPER_PARTITION_SIZE,
# which is not what board/partition_sizes.mk emits. The default (no block device
# list, metadata on super) is the correct single-super configuration.
BOARD_SUPER_PARTITION_GROUPS := lxx521_dynamic
BOARD_LXX521_DYNAMIC_PARTITION_LIST := system system_ext product vendor vendor_dlkm odm_dlkm

# ----------------------------------------------------------------- filesystems
TARGET_USERIMAGES_USE_EXT4 := true
TARGET_USERIMAGES_USE_F2FS := true
TARGET_USES_MKE2FS := true

# erofs first, ext4 as the fs_mgr fallback for every logical image (the layout
# this platform class ships; confirm against your unpacked stock images).
BOARD_SYSTEMIMAGE_FILE_SYSTEM_TYPE := erofs
BOARD_SYSTEM_EXTIMAGE_FILE_SYSTEM_TYPE := erofs
BOARD_PRODUCTIMAGE_FILE_SYSTEM_TYPE := erofs
BOARD_VENDORIMAGE_FILE_SYSTEM_TYPE := erofs
BOARD_VENDOR_DLKMIMAGE_FILE_SYSTEM_TYPE := erofs
BOARD_ODM_DLKMIMAGE_FILE_SYSTEM_TYPE := erofs
BOARD_USERDATAIMAGE_FILE_SYSTEM_TYPE := f2fs

BOARD_EROFS_COMPRESSOR := lz4hc
BOARD_EROFS_PCLUSTER_SIZE := 16384

# ----------------------------------------------------------------- AVB
# The bootloader is unlocked for flashing; vbmeta is re-signed with the local test
# key and flashed with --disable-verity --disable-verification. Restoring stock
# AVB (and OTA) requires the vendor's release key, which is not distributable.
BOARD_AVB_ENABLE := true
BOARD_AVB_ALGORITHM := SHA256_RSA4096
BOARD_AVB_KEY_PATH := external/avb/test/data/testkey_rsa4096.pem

BOARD_AVB_BOOT_ALGORITHM := SHA256_RSA4096
BOARD_AVB_BOOT_KEY_PATH := external/avb/test/data/testkey_rsa4096.pem
BOARD_AVB_BOOT_ROLLBACK_INDEX := 1
BOARD_AVB_BOOT_ROLLBACK_INDEX_LOCATION := 3

BOARD_AVB_VBMETA_SYSTEM := system system_ext
BOARD_AVB_VBMETA_SYSTEM_ALGORITHM := SHA256_RSA4096
BOARD_AVB_VBMETA_SYSTEM_KEY_PATH := external/avb/test/data/testkey_rsa4096.pem
BOARD_AVB_VBMETA_SYSTEM_ROLLBACK_INDEX := 1
BOARD_AVB_VBMETA_SYSTEM_ROLLBACK_INDEX_LOCATION := 1

BOARD_AVB_VBMETA_VENDOR := vendor product vendor_dlkm odm_dlkm
BOARD_AVB_VBMETA_VENDOR_ALGORITHM := SHA256_RSA4096
BOARD_AVB_VBMETA_VENDOR_KEY_PATH := external/avb/test/data/testkey_rsa4096.pem
BOARD_AVB_VBMETA_VENDOR_ROLLBACK_INDEX := 1
BOARD_AVB_VBMETA_VENDOR_ROLLBACK_INDEX_LOCATION := 2

# ----------------------------------------------------------------- recovery
# No recovery partition on this device (boot / init_boot / vendor_boot only), so
# recovery is packed into boot.img and flashed to the boot slot. init_boot and
# vendor_boot stay stock; the kernel-module payload and its location are
# firmware-specific and not packaged by this tree (see README "Known
# limitations").
BOARD_USES_RECOVERY_AS_BOOT := true
BOARD_MOVE_RECOVERY_RESOURCES_TO_VENDOR_BOOT := false

# The fstab is generated from the builder's own stock dump (system_dlkm lines
# commented out - this ROM does not build that partition).
LXX521_FSTAB := $(DEVICE_PATH)/board/fstab.mt6878
ifeq ($(wildcard $(LXX521_FSTAB)),)
$(error Missing $(LXX521_FSTAB). Generate it with: tools/gen_fstab.py --dump <stock-dump-dir>)
endif
TARGET_RECOVERY_FSTAB := $(LXX521_FSTAB)
TARGET_RECOVERY_PIXEL_FORMAT := RGBX_8888
TARGET_RECOVERY_UI_MARGIN_HEIGHT := 120

# The recovery init rc lives in recovery/root/, which build/make copies to the
# root of the recovery ramdisk. Do not use TARGET_RECOVERY_DEVICE_DIRS for this:
# it copies the top level of the named directory, so pointing it at the device
# tree would drop BoardConfig.mk and the whole tools/ tree into /.

# ----------------------------------------------------------------- properties
# system.prop is generated from the builder's stock dump (system partition must
# be unpacked: build_stock_dump.sh --all).
LXX521_SYSTEM_PROP := $(DEVICE_PATH)/system.prop
ifeq ($(wildcard $(LXX521_SYSTEM_PROP)),)
$(error Missing $(LXX521_SYSTEM_PROP). Generate it with: tools/gen_props.py --dump <stock-dump-dir> --system)
endif
TARGET_SYSTEM_PROP := $(LXX521_SYSTEM_PROP)

# ------------------------------------------------------------------ overlays
# The framework overlay lives in device.mk: DEVICE_PACKAGE_OVERLAYS is a product
# variable, so setting it here (board context) would be read by nobody. The
# overlay file itself is regenerated locally from `dumpsys display` on the
# builder's unit - device.mk hard-errors until it exists.

# ----------------------------------------------------------------- SELinux
# Vendor policy for the MTK blobs is device-owned; the platform policy already
# covers the AOSP-shaped HALs that MTK reuses (audio, bluetooth, gnss, sensors...).
BOARD_VENDOR_SEPOLICY_DIRS += $(DEVICE_PATH)/sepolicy/vendor
# Stock helper-binary labels for the builder's own extraction are generated by
# tools/gen_manifest.py into sepolicy/vendor/stock/ and included only when
# present, so a fresh clone stays build-clean until generation runs.
ifneq ($(wildcard $(DEVICE_PATH)/sepolicy/vendor/stock/file_contexts),)
BOARD_VENDOR_SEPOLICY_DIRS += $(DEVICE_PATH)/sepolicy/vendor/stock
endif

# ----------------------------------------------------------------- VINTF
# The framework compatibility overlay is regenerated locally from the unit's
# own /vendor/etc/vintf/manifest.xml (README "VINTF overlay") - it is not
# shipped, because it is a transcription of the stock vendor manifest.
LXX521_FCM := $(DEVICE_PATH)/vintf/framework_compatibility_matrix.xml
ifeq ($(wildcard $(LXX521_FCM)),)
$(error Missing $(LXX521_FCM). Regenerate it from your unit: adb pull /vendor/etc/vintf/manifest.xml, then mark the entries this framework must re-allow as optional - see README "VINTF overlay")
endif
DEVICE_FRAMEWORK_COMPATIBILITY_MATRIX_FILE := $(LXX521_FCM)

# ----------------------------------------------------------------- build quirks
# MTK vendor images ship duplicate rules and prebuilt ELF copies that A15 Soong
# rejects by default.
BUILD_BROKEN_DUP_RULES := true
BUILD_BROKEN_ELF_PREBUILT_PRODUCT_COPY_FILES := true
BUILD_BROKEN_MISSING_REQUIRED_MODULES := true
BUILD_BROKEN_ENFORCE_SYSPROP_FILES := true
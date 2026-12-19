#
# BoardConfig.mk - Lava Play Ultra 5G (LXX521), MediaTek MT6878 / Dimensity 7300
#
# Target: LineageOS 22.x (Android 15, API 35).
#
# Why 22.x and not 21.x: the stock vendor manifest is <manifest version="7.0"
# target-level="8"> - FCM level 8 is the Android 15 compatibility matrix. An
# Android 14 framework only provides FCM 7 and rejects that manifest. The stock
# system is API 35 while ro.vendor.api_level is 34, i.e. the vendor image is one
# Treble level behind the system, which is the supported combination.
#
# Every device-specific value below was read from the running stock build
# LAVA/LXX521/LXX521:15/AP3A.240905.015.A2/260810 unless marked DERIVED.
#

DEVICE_PATH := device/lava/lxx521

# ----------------------------------------------------------------- architecture
# ro.product.cpu.abilist = arm64-v8a, ro.zygote = zygote64 -> 64-bit only userspace.
# MT6878 = 4x Cortex-A78 + 4x Cortex-A55 (ro.product.board = k6878v1_64).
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
TARGET_OTA_ASSERT_DEVICE := LXX521,lxx521

# ----------------------------------------------------------------- platform
TARGET_BOARD_PLATFORM := mt6878
TARGET_BOOTLOADER_BOARD_NAME := mt6878
TARGET_BOARD_PLATFORM_GPU := mali-g615

# ----------------------------------------------------------------- kernel
# The stock kernel is GKI: uname = 6.1.115-android14-11-g6b18f0b574ab-ab12901745 and
# /proc/config.gz reports CONFIG_ARCH_MEDIATEK=n - every MTK driver is a signed
# vendor module (local stock inspection reported 210 .ko under /vendor/lib/modules;
# this tree does not package .ko files and the module location is unconfirmed).
# Two build modes are supported:
#
#   A. prebuilt GKI kernel + stock modules (default, no source needed)
#   B. build kernel/mediatek/mt6878 from source when Lava publishes the GPL drop
#
# Mode B only works if the module vermagic and CONFIG_MODVERSIONS CRCs match the
# stock modules, otherwise the vendor modules refuse to load (MODVERSIONS=y,
# MODULE_SIG_ALL=y, MODULE_SIG_FORCE is off).
TARGET_KERNEL_ARCH := arm64
TARGET_KERNEL_VERSION := 6.1
BOARD_KERNEL_PAGESIZE := 4096
BOARD_KERNEL_IMAGE_NAME := Image
BOARD_BOOT_HEADER_VERSION := 4
BOARD_INIT_BOOT_HEADER_VERSION := 4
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

# Stock layout: erofs first, ext4 as the fs_mgr fallback for every logical image.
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
# AVB (and OTA) requires Lava's release key, which is not distributable.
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
# vendor_boot stay stock; the module payload/location reported by local stock
# inspection is unconfirmed and not packaged by this tree (see README).
BOARD_USES_RECOVERY_AS_BOOT := true
BOARD_MOVE_RECOVERY_RESOURCES_TO_VENDOR_BOOT := false
TARGET_RECOVERY_FSTAB := $(DEVICE_PATH)/fstab.mt6878
TARGET_RECOVERY_PIXEL_FORMAT := RGBX_8888
TARGET_RECOVERY_UI_MARGIN_HEIGHT := 120

# The recovery init rc lives in recovery/root/, which build/make copies to the
# root of the recovery ramdisk. Do not use TARGET_RECOVERY_DEVICE_DIRS for this:
# it copies the top level of the named directory, so pointing it at the device
# tree would drop BoardConfig.mk, the 213 KB defconfig and tools/ into /.

# ----------------------------------------------------------------- properties
TARGET_SYSTEM_PROP := $(DEVICE_PATH)/system.prop

# ------------------------------------------------------------------ overlays
# The framework overlay lives in device.mk: DEVICE_PACKAGE_OVERLAYS is a product
# variable, so setting it here (board context) would be read by nobody.

# ----------------------------------------------------------------- SELinux
# Vendor policy for the MTK blobs is device-owned; the platform policy already
# covers the AOSP-shaped HALs that MTK reuses (audio, bluetooth, gnss, sensors...).
BOARD_VENDOR_SEPOLICY_DIRS += $(DEVICE_PATH)/sepolicy/vendor

# ----------------------------------------------------------------- VINTF
DEVICE_FRAMEWORK_COMPATIBILITY_MATRIX_FILE := $(DEVICE_PATH)/vintf/framework_compatibility_matrix.xml

# ----------------------------------------------------------------- build quirks
# MTK vendor images ship duplicate rules and prebuilt ELF copies that A15 Soong
# rejects by default.
BUILD_BROKEN_DUP_RULES := true
BUILD_BROKEN_ELF_PREBUILT_PRODUCT_COPY_FILES := true
BUILD_BROKEN_MISSING_REQUIRED_MODULES := true
BUILD_BROKEN_ENFORCE_SYSPROP_FILES := true

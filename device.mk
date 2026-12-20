#
# device.mk - Lava Play Ultra 5G (lxx521 / MediaTek MT6878)
#
# Product state is split three ways:
#   device.mk          - AOSP/Lineage surface, config copies, feature declarations
#   vendor_props.mk    - GENERATED (tools/gen_props.py) from the builder's own
#                        stock dump: the ro.hardware.*/ro.vendor.* props the
#                        MTK blobs need
#   lxx521-vendor.mk   - GENERATED (extract-files.sh + tools/gen_manifest.py +
#                        tools/gen_vendor_makefiles.py) from the builder's own
#                        stock extraction: the vendor blobs
#
# No stock-derived data lives in this tree. Hard $(error) checks fire at lunch
# until every generated input exists - see README "Build instructions".
#

DEVICE_PATH := device/lava/lxx521

# ---------------------------------------------------------------- hard checks
ifeq ($(wildcard $(DEVICE_PATH)/vendor_props.mk),)
$(error Missing vendor_props.mk. Generate it: tools/gen_props.py --dump <stock-dump-dir> [--system])
endif
ifeq ($(wildcard $(DEVICE_PATH)/board/fstab.mt6878),)
$(error Missing board/fstab.mt6878. Generate it: tools/gen_fstab.py --dump <stock-dump-dir>)
endif
ifeq ($(wildcard $(DEVICE_PATH)/overlay/frameworks/base/core/res/res/values/config.xml),)
$(error Missing the display overlay $(DEVICE_PATH)/overlay/.../config.xml. Regenerate it from `adb shell dumpsys display` on your unit - see README "Display overlay")
endif

# Build-time framework overlay (cutout, peak refresh, stock auto-brightness
# curve). DEVICE_PACKAGE_OVERLAYS is a product variable - it does nothing in
# BoardConfig.mk.
DEVICE_PACKAGE_OVERLAYS += $(DEVICE_PATH)/overlay

# Vendor properties (EGL/gralloc/HWC selectors, Mali EGL config table, AEE, WLAN).
$(call inherit-product, $(DEVICE_PATH)/vendor_props.mk)

# The blob makefile is generated from the builder's own extraction. Hard inherit
# on purpose: a build that silently loses /vendor boots to a black screen and
# reads like a kernel bug, which costs far more time than a missing-file error
# at lunch.
$(call inherit-product, vendor/lava/lxx521/lxx521-vendor.mk)

# ------------------------------------------------------------------ configs
# Second-stage fstab, generated from the builder's stock dump with the
# system_dlkm entries commented out (this ROM does not build that partition).
# This is what /vendor/etc/fstab.mt6878 serves once the system is up, and what
# recovery reads. The stock blobs deliberately do not carry a second copy.
PRODUCT_COPY_FILES += \
    $(DEVICE_PATH)/board/fstab.mt6878:$(TARGET_COPY_OUT_VENDOR)/etc/fstab.mt6878

# System-side init additions: MTK vendor mounts need a restorecon pass because
# the stock sepolicy that labelled them is not part of this build.
# AUDIT NOTE: Lineage 22.2 init.rc does not wildcard-import /system/etc/init/*.rc
# (verified against source), so this copy alone does not execute the rc - see
# the warning header in rootdir/etc/init.lxx521.rc and README "Known
# limitations" for the verified fix path.
PRODUCT_COPY_FILES += \
    $(DEVICE_PATH)/rootdir/etc/init.lxx521.rc:$(TARGET_COPY_OUT_SYSTEM)/etc/init/init.lxx521.rc

# No android.hardware.*.xml copies here. The stock vendor partition ships
# /vendor/etc/permissions/*.prebuilt.xml declarations as blobs (telephony,
# wifi, bluetooth, sensors, gps, fingerprint, opengles, vulkan,
# handheld_core_hardware, ...). Adding AOSP versions on top would duplicate
# every declaration and hide what the vendor actually declared.

# ------------------------------------------------------------------ telephony
# Dual-SIM MTK handset. The values below are standard configuration for that
# class; the stock build runs DSDS with VoLTE/VoNR/VoWiFi - confirm the
# corresponding props (persist.radio.multisim.config, ro.telephony.default_network
# and the vendor msim/volte props) against `getprop` on your unit.
PRODUCT_PROPERTY_OVERRIDES += \
    persist.radio.multisim.config=dsds \
    ro.telephony.default_network=26
#
# lineage_lxx521.mk - product definition for the Lava Play Ultra 5G
#
# Product identity is NOT stored in this tree. Brand/model/manufacturer are
# stock-derived identifiers; the builder writes them locally into
# board/device_identity.mk (gitignored) from their own unit:
#
#   adb shell getprop ro.product.brand         -> PRODUCT_BRAND
#   adb shell getprop ro.product.model         -> PRODUCT_MODEL
#   adb shell getprop ro.product.manufacturer  -> PRODUCT_MANUFACTURER
#   adb shell getprop ro.product.name          -> PRODUCT_SYSTEM_NAME
#   adb shell getprop ro.product.device        -> PRODUCT_SYSTEM_DEVICE
#                                            + TARGET_OTA_ASSERT_DEVICE
#
# Whether to also match the stock ro.build.fingerprint is a builder decision:
# it affects Play Integrity and how the ROM identifies itself (README
# "Device identity").
#
# Hardware feature declarations are NOT copied here. The stock vendor partition
# ships /vendor/etc/permissions/*.prebuilt.xml as blobs; adding AOSP's versions
# on top would duplicate every declaration and hide what the vendor actually
# declared.
#

$(call inherit-product, $(SRC_TARGET_DIR)/product/core_64_bit_only.mk)

$(call inherit-product, device/lava/lxx521/device.mk)

$(call inherit-product, vendor/lineage/config/common_full_phone.mk)

# ------------------------------------------------------------------ identity
LXX521_IDENTITY := device/lava/lxx521/board/device_identity.mk
ifeq ($(wildcard $(LXX521_IDENTITY)),)
$(error Missing $(LXX521_IDENTITY). Create it with PRODUCT_BRAND, PRODUCT_MODEL, PRODUCT_MANUFACTURER, PRODUCT_SYSTEM_NAME, PRODUCT_SYSTEM_DEVICE and TARGET_OTA_ASSERT_DEVICE taken from your unit's getprop - see README "Device identity")
endif
include $(LXX521_IDENTITY)

PRODUCT_NAME := lineage_lxx521
PRODUCT_DEVICE := lxx521

# Android 15 = API 35; matches ro.product.first_api_level on the stock build
# (verify on your unit). ro.vendor.api_level stays one Treble level behind -
# the combination the FCM overlay in vintf/ is written for.
PRODUCT_SHIPPING_API_LEVEL := 35

# Stock does not enable low-RAM mode (verify: getprop ro.config.low_ram).
PRODUCT_CHARACTERISTICS := phone
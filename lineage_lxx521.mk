#
# lineage_lxx521.mk - product definition for the Lava Play Ultra 5G
#
# Product identity is taken verbatim from the stock build:
#   ro.build.fingerprint = LAVA/LXX521/LXX521:15/AP3A.240905.015.A2/260810:user/release-keys
#   ro.product.brand     = LAVA
#   ro.product.model     = LAVA LXX521
#   ro.product.name      = LXX521
#   ro.product.device    = LXX521   (the tree and the build use the lowercase lxx521)
#   ro.product.first_api_level = 35
#
# Hardware feature declarations are NOT copied here. The stock vendor partition
# already ships /vendor/etc/permissions/*.prebuilt.xml (45 files: telephony.gsm,
# telephony.ims, wifi, wifi.direct, bluetooth, bluetooth_le, all five sensors,
# gps, fingerprint, opengles.aep, vulkan 1.3, handheld_core_hardware, ...) and
# those files are carried over as blobs. Adding AOSP's versions on top would
# duplicate every declaration and hide the one thing worth knowing: what Lava
# actually declared.
#

$(call inherit-product, $(SRC_TARGET_DIR)/product/core_64_bit_only.mk)

$(call inherit-product, device/lava/lxx521/device.mk)

$(call inherit-product, vendor/lineage/config/common_full_phone.mk)

PRODUCT_NAME := lineage_lxx521
PRODUCT_DEVICE := lxx521
PRODUCT_BRAND := LAVA
PRODUCT_MODEL := LAVA LXX521
PRODUCT_MANUFACTURER := LAVA

PRODUCT_SYSTEM_NAME := LXX521
PRODUCT_SYSTEM_DEVICE := LXX521

# Matches ro.product.first_api_level on the stock build. ro.vendor.api_level
# stays at 34 (the vendor image is one Treble level behind the system), which is
# the combination the FCM overlay in vintf/ is written for.
PRODUCT_SHIPPING_API_LEVEL := 35

# 6 GB RAM (ro.config.low_ram is unset on stock, so no low-RAM tuning).
PRODUCT_CHARACTERISTICS := phone

#
# Vendor properties - values read live from the stock build with getprop.
# Nothing here is guessed; empty values and values containing whitespace were dropped
# because PRODUCT_VENDOR_PROPERTIES is whitespace separated.
#
# These land in /vendor/build.prop. The EGL/gralloc/HWC selectors are mandatory:
# without ro.hardware.egl=meow the Mali loader picks the wrong backend and
# SurfaceFlinger dies at boot with "eglInitialize failed".
#
PRODUCT_VENDOR_PROPERTIES += \
    ro.hardware.egl=meow \
    ro.hardware.gralloc=common \
    ro.hardware.hwcomposer=mtk_common \
    ro.hardware.vulkan=mali \
    ro.opengles.version=196610 \
    ro.mediatek.rsc_name=default \
    ro.mediatek.version.branch=alps-mp-v0.mssi1 \
    ro.mediatek.version.release=alps-mp-v0.mp1.rc-V13.19_ontim.xr.v0mp1rc.k6991v1.64_P24 \
    ro.mediatek.wlan.p2p=1 \
    ro.mediatek.wlan.wsc=1 \
    ro.vendor.aee.build.info=customer \
    ro.vendor.aee.convert64=1 \
    ro.vendor.aee.enforcing=default \
    ro.vendor.afbc.enable=3 \
    ro.vendor.init.sensor.rc=init.sensor_2_0.rc \
    ro.vendor.mediatek.platform=MT6878 \
    ro.vendor.mediatek.version.branch=alps-mp-u0.mp1 \
    ro.vendor.mediatek.version.release=alps-mp-u0.mp1-V10.49 \
    ro.vendor.arm.egl.configs.nv12.hal_format=0x200 \
    ro.vendor.arm.egl.configs.nv12.recordable=true \
    ro.vendor.arm.egl.configs.nv16.hal_format=0x10 \
    ro.vendor.arm.egl.configs.nv16.recordable=true \
    ro.vendor.arm.egl.configs.nv21.hal_format=0x201 \
    ro.vendor.arm.egl.configs.nv21.recordable=true \
    ro.vendor.arm.egl.configs.p010.hal_format=0x204 \
    ro.vendor.arm.egl.configs.p010.recordable=true \
    ro.vendor.arm.egl.configs.p210.hal_format=0x205 \
    ro.vendor.arm.egl.configs.p210.recordable=true \
    ro.vendor.arm.egl.configs.r10_g10_b10_a2_32bit_fixed.framebuffer_target=false \
    ro.vendor.arm.egl.configs.r10_g10_b10_a2_32bit_fixed.hal_format=0x2b \
    ro.vendor.arm.egl.configs.r10_g10_b10_a2_32bit_fixed.recordable=false \
    ro.vendor.arm.egl.configs.r16_g16_b16_a16_64bit_float.framebuffer_target=false \
    ro.vendor.arm.egl.configs.r16_g16_b16_a16_64bit_float.hal_format=0x16 \
    ro.vendor.arm.egl.configs.r16_g16_b16_a16_64bit_float.recordable=false \
    ro.vendor.arm.egl.configs.r5_g6_b5_a0_16bit_fixed.framebuffer_target=false \
    ro.vendor.arm.egl.configs.r5_g6_b5_a0_16bit_fixed.hal_format=0x4 \
    ro.vendor.arm.egl.configs.r5_g6_b5_a0_16bit_fixed.recordable=false \
    ro.vendor.arm.egl.configs.r8_g8_b8_a0_24bit_fixed.framebuffer_target=false \
    ro.vendor.arm.egl.configs.r8_g8_b8_a0_24bit_fixed.hal_format=0x2 \
    ro.vendor.arm.egl.configs.r8_g8_b8_a0_24bit_fixed.recordable=false \
    ro.vendor.arm.egl.configs.r8_g8_b8_a0_24bit_yuv_special.framebuffer_target=false \
    ro.vendor.arm.egl.configs.r8_g8_b8_a0_24bit_yuv_special.hal_format=0x23 \
    ro.vendor.arm.egl.configs.r8_g8_b8_a0_32bit_fixed.framebuffer_target=false \
    ro.vendor.arm.egl.configs.r8_g8_b8_a0_32bit_fixed.hal_format=0x2 \
    ro.vendor.arm.egl.configs.r8_g8_b8_a0_32bit_fixed.recordable=false \
    ro.vendor.arm.egl.configs.r8_g8_b8_a8_32bit_fixed.framebuffer_target=false \
    ro.vendor.arm.egl.configs.r8_g8_b8_a8_32bit_fixed.hal_format=0x1 \
    ro.vendor.arm.egl.configs.r8_g8_b8_a8_32bit_fixed.recordable=true \
    ro.vendor.arm.egl.configs.y0l2.hal_format=0x203 \
    ro.vendor.arm.egl.configs.y0l2.recordable=true \
    ro.vendor.arm.egl.configs.y210.hal_format=0x206 \
    ro.vendor.arm.egl.configs.y210.recordable=true \
    ro.vendor.arm.egl.configs.y410.hal_format=0x207 \
    ro.vendor.arm.egl.configs.y410.recordable=true \
    ro.vendor.arm.egl.configs.yuv420.hal_format=0x208 \
    ro.vendor.arm.egl.configs.yuv420.recordable=true \
    ro.vendor.arm.egl.configs.yuyv.hal_format=0x202 \
    ro.vendor.arm.egl.configs.yuyv.recordable=true \
    ro.vendor.arm.egl.configs.yvu420.hal_format=0x20e \
    ro.vendor.arm.egl.configs.yvu420.recordable=true \
    ro.vendor.arm.gralloc.afrc_chroma_usage_flags=0x100000000000000,0x80000000000000,0x180000000000000 \
    ro.vendor.arm.gralloc.afrc_chroma_usage_mask=0x180000000000000 \
    ro.vendor.arm.gralloc.afrc_luma_usage_flags=0x50000000,0x60000000,0x40000000 \
    ro.vendor.arm.gralloc.afrc_luma_usage_mask=0x70000000 \
    ro.vendor.arm.gralloc.afrc_rgba_usage_flags=0x50000000,0x60000000,0x40000000 \
    ro.vendor.arm.gralloc.afrc_rgba_usage_mask=0x70000000 \
    ro.vendor.arm.gralloc.force_back_buffer_usage_flags=0x40000000000000 \
    ro.vendor.arm.gralloc.force_back_buffer_usage_mask=0x40000000000000 \
    ro.vendor.arm.gralloc.no_afbc_usage_flags=0x200000000000000 \
    ro.vendor.arm.gralloc.no_afbc_usage_mask=0x1200000000000000 \
    ro.vendor.arm.gralloc.shared_access_usage_flags=0x10000000 \
    ro.vendor.arm.gralloc.shared_access_usage_mask=0x50000000


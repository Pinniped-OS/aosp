# SPDX-License-Identifier: Apache-2.0
#
# What every Steller product has, whatever the architecture or platform.
# The hardware layer is one set of vendor APEXes; a platform picks between
# variants of a kind on the kernel command line
# (androidboot.vendor.apex.<name>=<variant>), from its kargs.d file in the
# factory. Nothing here names a board.
#
# Derived from Raspberry Vanilla's device/brcm/rpi5 (android-17.0, b7a93bb).
# Not built yet: expect the first build to correct this file.

DEVICE_PATH := device/pinniped/steller

$(call inherit-product, $(SRC_TARGET_DIR)/product/core_64_bit_only.mk)
$(call inherit-product, $(SRC_TARGET_DIR)/product/full_base.mk)
$(call inherit-product, $(SRC_TARGET_DIR)/product/updatable_apex.mk)
$(call inherit-product, $(SRC_TARGET_DIR)/product/emulated_storage.mk)
$(call inherit-product, frameworks/native/build/tablet-7in-xhdpi-2048-dalvik-heap.mk)

PRODUCT_SHIPPING_API_LEVEL := 37
PRODUCT_CHARACTERISTICS := default
PRODUCT_SOONG_NAMESPACES += $(DEVICE_PATH)

# The image is the unit of update: bootc replaces all of it. APEXes are not
# compressed (they are read in place off the sealed root) and nothing
# updates one from /data.
OVERRIDE_PRODUCT_COMPRESSED_APEX := false
PRODUCT_VENDOR_PROPERTIES += \
    ro.vendor.disable_rename_eth0=1

# Graphics: GBM allocator on Mesa, DRM composer. No Mesa package yet, so no
# EGL or Vulkan APEX is listed and SurfaceFlinger has nothing to render
# with. See docs/hardware-layer.md.
PRODUCT_PACKAGES += \
    com.android.hardware.graphics.allocator.minigbm_gbm_mesa \
    com.android.hardware.graphics.composer.drm_hwcomposer

# Keys: software only. No hardware-backed keystore, no attestation.
PRODUCT_PACKAGES += \
    com.android.hardware.gatekeeper.nonsecure \
    com.android.hardware.keymint.rust_nonsecure

# AOSP's default implementations.
PRODUCT_PACKAGES += \
    com.android.hardware.power \
    com.android.hardware.thermal \
    com.android.hardware.usb \
    com.android.hardware.drm.clearkey

# Wi-Fi on nl80211, with AOSP's HAL and wpa_supplicant.
PRODUCT_PACKAGES += \
    com.android.hardware.wifi \
    libwpa_client \
    wificond
PRODUCT_COPY_FILES += \
    frameworks/native/data/etc/android.hardware.wifi.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.hardware.wifi.xml \
    frameworks/native/data/etc/android.hardware.ethernet.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.hardware.ethernet.xml \
    frameworks/native/data/etc/android.hardware.usb.host.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.hardware.usb.host.xml

# Not here yet, each needing a choice of implementation
# (docs/hardware-layer.md): audio, Bluetooth, sensors, health, codecs.
# Not planned: telephony, camera.

PRODUCT_COPY_FILES += \
    $(DEVICE_PATH)/init/init.steller.rc:$(TARGET_COPY_OUT_VENDOR)/etc/init/hw/init.steller.rc \
    $(DEVICE_PATH)/init/ueventd.steller.rc:$(TARGET_COPY_OUT_VENDOR)/etc/ueventd.rc \
    $(DEVICE_PATH)/cgroups.json:$(TARGET_COPY_OUT_VENDOR)/etc/cgroups.json

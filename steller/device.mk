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
$(call inherit-product, $(SRC_TARGET_DIR)/product/updatable_apex.mk)
$(call inherit-product, $(SRC_TARGET_DIR)/product/emulated_storage.mk)
$(call inherit-product, frameworks/native/build/tablet-7in-xhdpi-2048-dalvik-heap.mk)

PRODUCT_SHIPPING_API_LEVEL := 37
PRODUCT_AAPT_CONFIG := normal mdpi hdpi
PRODUCT_AAPT_PREF_CONFIG := mdpi
PRODUCT_CHARACTERISTICS := tablet,nosdcard
PRODUCT_SOONG_NAMESPACES += $(DEVICE_PATH)

# The image is the unit of update: bootc replaces all of it. APEXes are not
# compressed (they are read in place off the sealed root) and nothing
# updates one from /data.
OVERRIDE_PRODUCT_COMPRESSED_APEX := false

# Graphics: Mesa, a GBM allocator on it, and the DRM composer. Mesa's build
# files are generated for the architecture being built (mesa/README.md).
# Which Vulkan driver loads is the platform's choice, on the kernel command
# line: androidboot.hardware.vulkan=<intel|radeon|freedreno|broadcom|panfrost>.
PRODUCT_PACKAGES += \
    com.android.hardware.egl.mesa \
    com.android.hardware.vulkan.mesa \
    com.android.hardware.graphics.allocator.minigbm_gbm_mesa \
    com.android.hardware.graphics.composer.drm_hwcomposer

# Keys: software only. No hardware-backed keystore, no attestation.
PRODUCT_PACKAGES += \
    com.android.hardware.gatekeeper.nonsecure \
    com.android.hardware.keymint.rust_nonsecure

# AOSP's default implementations. Health reads /sys/class/power_supply, so
# a battery shows where the kernel has one. Audio is AOSP's default HAL.
PRODUCT_PACKAGES += \
    android.hardware.health-service.example \
    com.android.hardware.audio \
    com.android.hardware.power \
    com.android.hardware.thermal \
    com.android.hardware.usb \
    com.android.hardware.drm.clearkey

# The system never suspends: a service holds a wake lock from boot. Suspend
# on a mainline kernel is its own piece of work (docs/hardware-layer.md).
PRODUCT_PACKAGES += \
    com.android.hardware.suspend_blocker.steller

# Wi-Fi on nl80211, with AOSP's HAL and wpa_supplicant.
PRODUCT_PACKAGES += \
    com.android.hardware.wifi \
    com.android.hardware.wifi.hostapd.steller \
    com.android.hardware.wifi.supplicant.steller \
    libwpa_client \
    wificond
PRODUCT_COPY_FILES += \
    frameworks/native/data/etc/android.hardware.wifi.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.hardware.wifi.xml \
    frameworks/native/data/etc/android.hardware.touchscreen.multitouch.jazzhand.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.hardware.touchscreen.multitouch.jazzhand.xml \
    frameworks/native/data/etc/android.hardware.ethernet.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.hardware.ethernet.xml \
    frameworks/native/data/etc/android.hardware.usb.host.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.hardware.usb.host.xml

# Not here yet, each needing a choice of implementation
# (docs/hardware-layer.md): Bluetooth, sensors, hardware codecs.
# Not planned: telephony, camera.

PRODUCT_COPY_FILES += \
    $(DEVICE_PATH)/init/init.steller.rc:$(TARGET_COPY_OUT_VENDOR)/etc/init/hw/init.steller.rc \
    $(DEVICE_PATH)/init/ueventd.steller.rc:$(TARGET_COPY_OUT_VENDOR)/etc/ueventd.rc \
    $(DEVICE_PATH)/fstab.steller:$(TARGET_COPY_OUT_VENDOR)/etc/fstab.steller \
    $(DEVICE_PATH)/cgroups.json:$(TARGET_COPY_OUT_VENDOR)/etc/cgroups.json

# AOSP's generic system with its large-screen UI, as Raspberry Vanilla's
# tablet product has it. The check stops the build at once if a package
# named above doesn't exist.
$(call inherit-product, $(SRC_TARGET_DIR)/product/full_base.mk)
$(call enforce-product-packages-exist,com.android.ranging vendor_supplemental_security_patches.xml vendor_tracing_descriptors)
$(call inherit-product, $(SRC_TARGET_DIR)/product/large_screen_common.mk)
PRODUCT_COPY_FILES += \
    frameworks/native/data/etc/android.software.freeform_window_management.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.software.freeform_window_management.xml \
    frameworks/native/data/etc/tablet_core_hardware.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/tablet_core_hardware.xml
PRODUCT_VENDOR_PROPERTIES += \
    ro.lockscreen.disable.default=true

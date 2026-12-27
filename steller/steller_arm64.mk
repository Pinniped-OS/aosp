# SPDX-License-Identifier: Apache-2.0
#
# Steller for arm64: AOSP's phone and tablet UI on a mainline kernel.

$(call inherit-product, device/pinniped/steller/device.mk)

PRODUCT_NAME := steller_arm64
PRODUCT_DEVICE := steller_arm64
PRODUCT_BRAND := Pinniped
PRODUCT_MODEL := Steller (arm64)
PRODUCT_MANUFACTURER := Pinniped OS

# Mesa for this architecture: its own tree and Soong namespace (mesa/README.md).
# Off until that tree is in the manifest.
# PRODUCT_SOONG_NAMESPACES += external/mesa3d-steller-aarch64
# PRODUCT_PACKAGES += com.android.hardware.egl.mesa

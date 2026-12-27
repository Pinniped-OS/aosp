# SPDX-License-Identifier: Apache-2.0
#
# Steller for x86_64: AOSP's phone and tablet UI on a mainline kernel.

$(call inherit-product, device/pinniped/steller/device.mk)

PRODUCT_NAME := steller_x86_64
PRODUCT_DEVICE := steller_x86_64
PRODUCT_BRAND := Pinniped
PRODUCT_MODEL := Steller (x86_64)
PRODUCT_MANUFACTURER := Pinniped OS


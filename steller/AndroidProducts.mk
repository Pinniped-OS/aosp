# SPDX-License-Identifier: Apache-2.0

PRODUCT_MAKEFILES := \
    $(LOCAL_DIR)/steller_x86_64.mk \
    $(LOCAL_DIR)/steller_arm64.mk

COMMON_LUNCH_CHOICES := \
    steller_x86_64-trunk_staging-userdebug \
    steller_x86_64-trunk_staging-user \
    steller_arm64-trunk_staging-userdebug \
    steller_arm64-trunk_staging-user

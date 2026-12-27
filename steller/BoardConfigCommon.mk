# SPDX-License-Identifier: Apache-2.0
#
# Board settings shared by every Steller device.
#
# There is no boot image, kernel, recovery or bootloader in this build: the
# kernel and initramfs come from the factory's Linux stage, and bootc
# installs and updates the result. Partitions are built only so their
# contents can be unpacked into one root tree (scripts/export-root.sh).

DEVICE_PATH := device/pinniped/steller

TARGET_NO_BOOTLOADER := true
TARGET_NO_KERNEL := true
TARGET_NO_RECOVERY := true
BOARD_USES_METADATA_PARTITION := true

TARGET_COPY_OUT_VENDOR := vendor
TARGET_COPY_OUT_PRODUCT := product
TARGET_COPY_OUT_SYSTEM_EXT := system_ext
# EROFS, as Cuttlefish's are: it can be read back into files without being
# mounted (scripts/unpack-partitions.sh), which a container build can't do.
# Nothing ever mounts these images, so the choice costs nothing at run time.
TARGET_USERIMAGES_SPARSE_EROFS_DISABLED := true
BOARD_SYSTEMIMAGE_FILE_SYSTEM_TYPE := erofs
BOARD_VENDORIMAGE_FILE_SYSTEM_TYPE := erofs
BOARD_PRODUCTIMAGE_FILE_SYSTEM_TYPE := erofs
BOARD_SYSTEM_EXTIMAGE_FILE_SYSTEM_TYPE := erofs
BOARD_EROFS_COMPRESSOR := lz4
BOARD_FLASH_BLOCK_SIZE := 4096
# Sizes only bound the build's images; nothing is flashed.
BOARD_SYSTEMIMAGE_PARTITION_SIZE := 3221225472
BOARD_VENDORIMAGE_PARTITION_SIZE := 536870912
BOARD_PRODUCTIMAGE_PARTITION_SIZE := 1073741824
BOARD_SYSTEM_EXTIMAGE_PARTITION_SIZE := 536870912

TARGET_BOARD_PLATFORM := steller
TARGET_BOOTLOADER_BOARD_NAME := steller
# A desktop monitor's density. A phone or tablet wants more: `wm density`
# for now, a platform setting later.
TARGET_SCREEN_DENSITY := 160

DEVICE_MANIFEST_FILE := $(DEVICE_PATH)/manifest.xml
BOARD_VENDOR_SEPOLICY_DIRS += $(DEVICE_PATH)/sepolicy

TARGET_VENDOR_PROP += $(DEVICE_PATH)/vendor.prop

BOARD_WPA_SUPPLICANT_DRIVER := NL80211
BOARD_HOSTAPD_DRIVER := NL80211
WPA_SUPPLICANT_VERSION := VER_0_8_X

#!/bin/bash
# Configures Mesa for Android with the NDK, for ninja-to-soong to translate.
#
#   mesa/gen-ninja.sh <mesa-source> <build-dir> <ndk-dir> <aarch64|x86_64>
#
# The drivers are the ones Steller's platforms use on that architecture.
# Derived from ninja-to-soong's scripts/mesa3d-rpi/gen-ninja.sh.
# SPDX-License-Identifier: Apache-2.0
set -euo pipefail

src="$1"
build="$2"
ndk="$3"
arch="$4"
here="$(dirname "$(realpath "${BASH_SOURCE[0]}")")"
platform=37

# shellcheck source=mesa/drivers.sh
source "${here}/drivers.sh"
steller_drivers "${arch}"

cross="${build}.cross"
mkdir -p "$(dirname "${build}")"
ANDROID_PLATFORM="${platform}" NDK_PATH="${ndk}" ARCH="${arch}" \
    envsubst < "${here}/cross.template" > "${cross}"

# STELLER_CLC names the directory holding the host's mesa_clc, vtn_bindgen2
# and panfrost_compile (build-clc.sh), and adds the drivers that need them.
PATH="${STELLER_CLC:+${STELLER_CLC}:}${PATH}" meson setup \
    --cross-file "${cross}" \
    --libdir lib64 \
    --sysconfdir=/system/vendor/etc \
    -Dbuildtype=release \
    -Dplatforms=android \
    -Dplatform-sdk-version="${platform}" \
    -Dandroid-stub=true \
    -Dallow-fallback-for=libdrm \
    -Degl-lib-suffix=_mesa \
    -Dgles-lib-suffix=_mesa \
    -Dgallium-drivers="${GALLIUM}" \
    -Dvulkan-drivers="${VULKAN}" \
    -Dgbm=enabled \
    -Dgbm-backends-path=/apex/com.android.hardware.graphics.allocator.minigbm_gbm_mesa/lib64 \
    -Degl=enabled \
    -Dllvm=disabled \
    -Dcpp_rtti=false \
    -Dlmsensors=disabled \
    -Dandroid-libbacktrace=disabled \
    -Dstrip=true \
    "${CLC_OPTIONS[@]}" \
    --reconfigure \
    --wipe \
    "${build}" \
    "${src}"

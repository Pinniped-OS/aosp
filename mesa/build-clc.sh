#!/bin/bash
# Builds Mesa's OpenCL tools for the build host: mesa_clc, vtn_bindgen2 and
# panfrost_compile. The Intel and Panfrost drivers run them while they
# build, so a cross build for Android needs them from the same Mesa source.
#
#   mesa/build-clc.sh <mesa-source> <build-dir>
#
# Leaves them in <build-dir>/bin. Needs LLVM and Clang development files,
# libclc, the LLVM SPIR-V translator and SPIRV-Tools on the host; LLVM_BIN
# names the directory holding llvm-config when it isn't on PATH.
# Derived from ninja-to-soong's scripts/desktop/mesa3d/*/build_mesa_clc.sh.
# SPDX-License-Identifier: Apache-2.0
set -euo pipefail

src="$1"
build="$2"

PATH="${LLVM_BIN:+${LLVM_BIN}:}${PATH}" meson setup \
    -Dplatforms= \
    -Dglx=disabled \
    -Degl=disabled \
    -Dgbm=disabled \
    -Dbuild-tests=false \
    -Dvulkan-drivers= \
    -Dgallium-drivers= \
    -Dgallium-rusticl=false \
    -Dbuildtype=release \
    -Dmesa-clc=enabled \
    -Dinstall-mesa-clc=true \
    -Dtools=panfrost \
    -Dstrip=true \
    --reconfigure \
    --wipe \
    "${build}" \
    "${src}"
meson compile -C "${build}"

mkdir -p "${build}/bin"
cp "${build}/src/compiler/clc/mesa_clc" "${build}/src/compiler/spirv/vtn_bindgen2" \
    "${build}/src/panfrost/clc/panfrost_compile" "${build}/bin/"

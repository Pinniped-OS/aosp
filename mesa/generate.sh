#!/bin/bash
# Generates Mesa's Android build files for one architecture.
#
#   mesa/generate.sh <aarch64|x86_64> <aosp-dir> <ninja-to-soong-dir>
#
# <aosp-dir>/external/mesa3d-steller-<arch> must hold the Mesa source, as a
# git checkout. <ninja-to-soong-dir> is a checkout of ninja-to-soong, built
# with `cargo build --release`. Writes Android.bp, meson_generated/ and
# apex/ into the Mesa tree, for committing there. See README.md.
set -euo pipefail

arch="${1:?usage: generate.sh <aarch64|x86_64> <aosp-dir> <ninja-to-soong-dir>}"
aosp="$(realpath "${2:?which AOSP tree}")"
n2s="$(realpath "${3:?where ninja-to-soong is}")"
here="$(dirname "$(realpath "${BASH_SOURCE[0]}")")"
tree="${aosp}/external/mesa3d-steller-${arch}"

# The project is compiled against the tool's library and loaded by it.
sysroot="$(rustc --print sysroot)"
export LD_LIBRARY_PATH="${n2s}/target/release:${sysroot}/lib"
# N2S_ARGS: more arguments for ninja-to-soong, such as -S to reuse a build.
# shellcheck disable=SC2086
(cd "${n2s}" && STELLER_ARCH="${arch}" ./target/release/ninja-to-soong \
    --aosp-path "${aosp}" --ext-proj-path "${here}/project.rs" --copy-to-aosp ${N2S_ARGS:-})

# The APEXes: one for EGL and the Gallium drivers, one per Vulkan driver.
mkdir -p "${tree}/apex"
find "${tree}/apex" -mindepth 1 -delete
cp -r "${here}/apex/egl" "${tree}/apex/egl"
drivers="$(grep -o -E 'name: "vulkan_[a-z]+"' "${tree}/Android.bp" | grep -o -E '[a-z]+"$' | tr -d '"' | sort)"
for driver in ${drivers}; do
    dir="${tree}/apex/vulkan"
    mkdir -p "${dir}"
    cp "${here}/apex/vulkan/apex_manifest.json" "${here}/apex/vulkan/apex_file_contexts" \
        "${here}/apex/vulkan/apex_linkerconfig.json" "${dir}/"
    [ -f "${dir}/Android.bp" ] || cp "${here}/apex/vulkan/Android.bp.head" "${dir}/Android.bp"
    sed -e '/^\/\//d' -e "s/@DRIVER@/${driver}/g" "${here}/apex/vulkan/Android.bp.in" >> "${dir}/Android.bp"
    sed "s/@DRIVER@/${driver}/g" "${here}/apex/vulkan/vulkan.rc.in" > "${dir}/android.hardware.vulkan.${driver}.rc"
done
echo "Vulkan drivers: ${drivers:-none}"

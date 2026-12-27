#!/bin/bash
# Generates Mesa's Android build files for one architecture.
#
#   mesa/generate.sh <aarch64|x86_64> <aosp-dir>
#
# <aosp-dir>/external/mesa3d-steller holds the Mesa source and
# <aosp-dir>/external/rust/ninja-to-soong the generator; both come from the
# manifest. Writes Android.bp, meson_generated/ and apex/ into the Mesa
# tree, and the architecture into .steller-arch there. See README.md.
#
# STELLER_CLC: the directory of the host's OpenCL tools (build-clc.sh).
# Without it, the Intel and Panfrost drivers are left out.
# N2S_DIR: another ninja-to-soong checkout. N2S_ARGS: more arguments for it,
# such as -S to reuse a build. N2S_TMP_PATH: where it builds.
set -euo pipefail

arch="${1:?usage: generate.sh <aarch64|x86_64> <aosp-dir>}"
aosp="$(realpath "${2:?which AOSP tree}")"
n2s="$(realpath "${N2S_DIR:-${aosp}/external/rust/ninja-to-soong}")"
here="$(dirname "$(realpath "${BASH_SOURCE[0]}")")"
tree="${aosp}/external/mesa3d-steller"

case "${arch}" in
    aarch64 | x86_64) ;;
    *) echo "Unknown architecture ${arch}" >&2; exit 1 ;;
esac
[ -f "${tree}/meson.build" ] || { echo "No Mesa source in ${tree}" >&2; exit 1; }

# Built with the host's Rust, like the project it loads.
[ -x "${n2s}/target/release/ninja-to-soong" ] || (cd "${n2s}" && cargo build --release)

# The source is Raspberry Vanilla's fork, which carries the files it
# generated for the Pi. Ours replace them.
rm -f "${tree}/.steller-arch"
find "${tree}" -name Android.bp -delete
mkdir -p "${tree}/apex"
find "${tree}/apex" -mindepth 1 -delete

# The project is compiled against the tool's library and loaded by it.
sysroot="$(rustc --print sysroot)"
export LD_LIBRARY_PATH="${n2s}/target/release:${sysroot}/lib"
# shellcheck disable=SC2086
(cd "${n2s}" && STELLER_ARCH="${arch}" ./target/release/ninja-to-soong \
    --aosp-path "${aosp}" --ext-proj-path "${here}/project.rs" --copy-to-aosp ${N2S_ARGS:-})

# The APEXes: one for EGL and the Gallium drivers, one for the Vulkan drivers.
# (Their Android.bp files are templates here, under another name: this
# repository is in the AOSP tree too, and Soong would read them twice.)
cp -r "${here}/apex/egl" "${tree}/apex/egl"
mv "${tree}/apex/egl/Android.bp.in" "${tree}/apex/egl/Android.bp"
drivers="$(grep -o -E 'name: "mesa3d-steller_vulkan_[a-z]+"' "${tree}/Android.bp" | grep -o -E '[a-z_0-9-]+"$' | tr -d '"' | sort)"
if [ -n "${drivers}" ]; then
    mkdir -p "${tree}/apex/vulkan"
    cp "${here}"/apex/vulkan/apex_* "${here}/apex/vulkan/android.hardware.vulkan.mesa.rc" "${tree}/apex/vulkan/"
    list="$(for d in ${drivers}; do printf '        "%s",\\n' "${d}"; done)"
    sed "s|^@DRIVERS@\$|${list%\\n}|" "${here}/apex/vulkan/Android.bp.in" > "${tree}/apex/vulkan/Android.bp"
fi
echo "${arch}" > "${tree}/.steller-arch"
echo "Vulkan drivers: $(echo "${drivers:-none}" | sed 's/mesa3d-steller_vulkan_//' | tr '\n' ' ')"

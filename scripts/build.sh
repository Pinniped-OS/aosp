#!/bin/bash
# Builds one Steller product.
#
#   scripts/build.sh <aosp-dir> <x86_64|arm64> [user|userdebug]
#
# Needs what AOSP needs (a 64-bit Linux host, about 400 GB of disk and 64 GB
# of memory) and what Mesa's generation needs (docs/builder.md). Not run yet
# as a whole: the Mesa step has been, on its own.
#
# STELLER_NO_CLC=1 leaves out the Intel and Panfrost drivers, and with them
# the need for LLVM on the host. STELLER_REGENERATE_MESA=1 generates Mesa's
# build files again even when they are for this architecture already.
#
# STELLER_ONLY=hardware builds the vendor partition and nothing else, for a
# seal whose other half (system, system_ext, product) comes prebuilt:
# docs/layers.md. Not run either.
set -euo pipefail

here="$(cd "$(dirname "$0")/.." && pwd)"
aosp="$(realpath "${1:?usage: build.sh <aosp-dir> <x86_64|arm64> [user|userdebug]}")"
arch="${2:?which architecture}"
variant="${3:-userdebug}"
case "${arch}" in
    x86_64) mesa_arch=x86_64 ;;
    arm64) mesa_arch=aarch64 ;;
    *) echo "Unknown architecture ${arch}" >&2; exit 1 ;;
esac

# Mesa's Android build files, for this architecture (mesa/README.md).
mesa="${aosp}/external/mesa3d-steller"
export N2S_TMP_PATH="${N2S_TMP_PATH:-${aosp}/out/steller-mesa}"
if [ "$(cat "${mesa}/.steller-arch" 2> /dev/null)" != "${mesa_arch}" ] || [ -n "${STELLER_REGENERATE_MESA:-}" ]; then
    if [ -z "${STELLER_NO_CLC:-}" ] && [ -z "${STELLER_CLC:-}" ]; then
        clc="${N2S_TMP_PATH}/clc"
        if [ ! -x "${clc}/bin/mesa_clc" ]; then
            [ -n "${LLVM_BIN:-}" ] || ! [ -d /usr/lib/llvm-20/bin ] || export LLVM_BIN=/usr/lib/llvm-20/bin
            mkdir -p "${N2S_TMP_PATH}"
            "${here}/mesa/build-clc.sh" "${mesa}" "${clc}"
        fi
        export STELLER_CLC="${clc}/bin"
    fi
    "${here}/mesa/generate.sh" "${mesa_arch}" "${aosp}"
fi

cd "${aosp}"
# The release configuration is lunch's middle word: cp4a for 17.0.0_r2, as
# in Raspberry Vanilla's instructions. (A tree has dozens; the first run
# that guessed one from their names guessed wrong.)
release="${STELLER_RELEASE:-cp4a}"
if [ ! -f "build/release/release_configs/${release}.textproto" ]; then
    echo "No release configuration ${release} in this tree. It has:" >&2
    find build/release/release_configs -maxdepth 1 -name '*.textproto' -printf '%f ' >&2
    exit 1
fi
# AOSP's setup script isn't written for these.
set +eu
# shellcheck disable=SC1091
source build/envsetup.sh
lunch "steller_${arch}-${release}-${variant}"
set -eu
# STELLER_KEEP_GOING=yes builds everything that can be built past a failure,
# so that one run shows every error and not only the first.
keep_going=""
[ "${STELLER_KEEP_GOING:-no}" = yes ] && keep_going="-k 0"
# shellcheck disable=SC2086 # keep_going is two words or none
case "${STELLER_ONLY:-}" in
    "") m -j"$(nproc)" ${keep_going} ;;
    hardware) m -j"$(nproc)" ${keep_going} vendorimage ;;
    *) echo "Unknown STELLER_ONLY=${STELLER_ONLY}" >&2; exit 1 ;;
esac

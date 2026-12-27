#!/bin/bash
# Builds one Steller product.
#
#   scripts/build.sh <aosp-dir> <x86_64|arm64> [user|userdebug]
#
# Needs what AOSP needs: a 64-bit Linux host, about 400 GB of disk and 64 GB
# of memory. Not run yet.
set -euo pipefail

aosp="${1:?usage: build.sh <aosp-dir> <x86_64|arm64> [user|userdebug]}"
arch="${2:?which architecture}"
variant="${3:-userdebug}"

cd "${aosp}"
# AOSP's setup script isn't written for these.
set +eu
# shellcheck disable=SC1091
source build/envsetup.sh
lunch "steller_${arch}-trunk_staging-${variant}"
set -eu
m -j"$(nproc)"

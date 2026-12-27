#!/bin/bash
# What the Containerfile's build stage runs: sync, build, and the partition
# images copied out of the cache mount to where the next stage finds them.
#
# /aosp is the cache mount holding the checkout and out/. Arguments come as
# the Containerfile's build arguments, in the environment.
set -euo pipefail

here="$(cd "$(dirname "$0")/.." && pwd)"
arch="${ARCH:?}"
variant="${VARIANT:-userdebug}"

if [ "${SYNC:-yes}" = yes ]; then
    AOSP_TAG="${AOSP_TAG:-}" "${here}/scripts/sync.sh" /aosp
else
    # The device tree still follows this repository.
    STELLER_SYNC=tree-only "${here}/scripts/sync.sh" /aosp
fi

# Fixed, so that a partition nothing changed in is the same layer in the
# next build: AOSP writes both into every partition's build.prop.
[ -z "${BUILD_DATETIME:-}" ] || export BUILD_DATETIME
[ -z "${BUILD_NUMBER:-}" ] || export BUILD_NUMBER
[ -z "${ONLY:-}" ] || export STELLER_ONLY="${ONLY}"
"${here}/scripts/build.sh" /aosp "${arch}" "${variant}"

product="/aosp/out/target/product/steller_${arch}"
mkdir -p /partitions
for part in system system_ext product vendor; do
    [ -f "${product}/${part}.img" ] || continue
    # With STELLER_ONLY=hardware, an image left by an earlier whole build
    # is not this build's.
    if [ -n "${ONLY:-}" ] && [ "${part}" != vendor ]; then
        continue
    fi
    cp --sparse=always "${product}/${part}.img" /partitions/
done
ls -l /partitions

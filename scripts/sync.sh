#!/bin/bash
# Checks out AOSP with Steller's additions.
#
#   scripts/sync.sh <aosp-dir>
#
# Needs repo, git, and about 150 GB for the checkout alone. Not run yet.
set -euo pipefail

AOSP_TAG="${AOSP_TAG:-android-17.0.0_r1}"
here="$(cd "$(dirname "$0")/.." && pwd)"
aosp="${1:?usage: sync.sh <aosp-dir>}"

mkdir -p "${aosp}"
cd "${aosp}"
repo init --depth=1 -u https://android.googlesource.com/platform/manifest -b "${AOSP_TAG}"
mkdir -p .repo/local_manifests
cp "${here}/manifests/steller.xml" .repo/local_manifests/steller.xml
repo sync -c --no-tags --no-clone-bundle -j"$(nproc)"

# This repository is the device tree. Copied in from its checked-out commit
# and not listed in the manifest, so the build uses exactly that commit.
# (Not a link: the build doesn't follow links to directories.)
mkdir -p device/pinniped
find device/pinniped -mindepth 1 -delete
git -C "${here}" archive HEAD | tar -x -C device/pinniped

"${here}/scripts/apply-patches.sh" "${aosp}"

#!/bin/bash
# Checks out AOSP with Steller's additions.
#
#   scripts/sync.sh <aosp-dir>
#
# Needs repo, git, and about 150 GB for the checkout alone. Not run yet.
set -euo pipefail

# The tag Raspberry Vanilla's android-17.0 trees, which the manifest takes
# the graphics stack from, are built against.
AOSP_TAG="${AOSP_TAG:-android-17.0.0_r2}"
here="$(cd "$(dirname "$0")/.." && pwd)"
aosp="${1:?usage: sync.sh <aosp-dir>}"

mkdir -p "${aosp}"
cd "${aosp}"
# STELLER_SYNC=tree-only leaves the checkout as it is and only brings this
# repository's copy in it up to date.
if [ "${STELLER_SYNC:-}" != tree-only ]; then
    repo init --depth=1 -u https://android.googlesource.com/platform/manifest -b "${AOSP_TAG}"
    mkdir -p .repo/local_manifests
    cp "${here}/manifests/steller.xml" .repo/local_manifests/steller.xml
    # -d: every project back at the manifest's revision, so that the patches
    # below, which a sync before this one left as commits, apply again.
    repo sync -c -d --force-sync --no-tags --no-clone-bundle --retry-fetches=3 -j"${SYNC_JOBS:-$(nproc)}"
fi

# This repository is the device tree. Copied in from its checked-out commit
# and not listed in the manifest, so the build uses exactly that commit.
# (Not a link: the build doesn't follow links to directories.) Where this
# isn't a git checkout, as in the Containerfile's build, the files are
# taken as they are.
mkdir -p device/pinniped
find device/pinniped -mindepth 1 -delete
if git -C "${here}" rev-parse --git-dir > /dev/null 2>&1; then
    git -C "${here}" archive HEAD | tar -x -C device/pinniped
else
    tar -C "${here}" -c . | tar -x -C device/pinniped
fi

if [ "${STELLER_SYNC:-}" != tree-only ]; then
    "${here}/scripts/apply-patches.sh" "${aosp}"
fi

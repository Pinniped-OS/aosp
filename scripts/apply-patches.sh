#!/bin/bash
# Applies patches/<project>/*.patch to the AOSP checkout, in order.
#
#   scripts/apply-patches.sh <aosp-dir>
#
# A project directory's name is its path with / written as _.
set -euo pipefail

here="$(cd "$(dirname "$0")/.." && pwd)"
aosp="${1:?usage: apply-patches.sh <aosp-dir>}"

shopt -s nullglob
for dir in "${here}"/patches/*/; do
    name="$(basename "${dir}")"
    project="${aosp}/${name//_//}"
    patches=("${dir}"*.patch)
    [ "${#patches[@]}" -gt 0 ] || continue
    [ -d "${project}" ] || { echo "No project at ${project} for patches/${name}" >&2; exit 1; }
    git -C "${project}" am --3way "${patches[@]}"
done

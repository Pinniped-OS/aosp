#!/bin/bash
# Runs a sync and a build and writes down what each cost: time, and the
# disk each part of the tree takes. For finding out what size of builder
# Steller needs, above all for the hardware half alone.
#
#   scripts/measure.sh <aosp-dir> <x86_64|arm64> <userdebug|user> <hardware|all> <report-dir>
#
# Runs inside the builder image (the Containerfile's builder stage), with
# <aosp-dir> and <report-dir> on the host. Writes <report-dir>/phases.tsv
# as it goes (phase, seconds, exit status), so a run that is cut short
# still says how far it got, and sizes.tsv (what, bytes). The partition
# images go to <report-dir>/partitions.
set -uo pipefail

here="$(cd "$(dirname "$0")/.." && pwd)"
usage="usage: measure.sh <aosp-dir> <x86_64|arm64> <userdebug|user> <hardware|all> <report-dir>"
aosp="${1:?${usage}}"
arch="${2:?${usage}}"
variant="${3:?${usage}}"
only="${4:?${usage}}"
report="${5:?${usage}}"
mkdir -p "${aosp}" "${report}/partitions"
: > "${report}/phases.tsv"
: > "${report}/sizes.tsv"

phase() {
    local name="$1" start="${SECONDS}" rc=0
    shift
    echo "::group::${name}"
    "$@" > >(tee "${report}/${name}.log") 2>&1 || rc=$?
    echo "::endgroup::"
    printf '%s\t%s\t%s\n' "${name}" "$((SECONDS - start))" "${rc}" >> "${report}/phases.tsv"
    return "${rc}"
}
size() {
    local what="$1" path="$2"
    [ -e "${path}" ] || return 0
    printf '%s\t%s\n' "${what}" "$(du -sb "${path}" | cut -f1)" >> "${report}/sizes.tsv"
}
sizes() {
    : > "${report}/sizes.tsv"
    size "checkout: git data (.repo)" "${aosp}/.repo"
    size "checkout: prebuilts" "${aosp}/prebuilts"
    size "checkout: external" "${aosp}/external"
    size "out: soong" "${aosp}/out/soong"
    size "out: host" "${aosp}/out/host"
    size "out: target" "${aosp}/out/target"
    size "out: Mesa's generation" "${aosp}/out/steller-mesa"
    size "out" "${aosp}/out"
    size "everything" "${aosp}"
}

# Fewer fetches at once than the machine has processors: AOSP's servers
# turn away a client that asks for too much.
export SYNC_JOBS="${SYNC_JOBS:-12}"
failed=
phase sync "${here}/scripts/sync.sh" "${aosp}" || failed=sync
sizes
if [ -z "${failed}" ]; then
    case "${only}" in
        hardware) export STELLER_ONLY=hardware ;;
        all) ;;
        *) echo "Unknown ${only}" >&2; exit 1 ;;
    esac
    phase build env STELLER_KEEP_GOING=yes "${here}/scripts/build.sh" "${aosp}" "${arch}" "${variant}" || failed=build
    sizes
fi

product="${aosp}/out/target/product/steller_${arch}"
for part in system system_ext product vendor; do
    [ -f "${product}/${part}.img" ] || continue
    cp "${product}/${part}.img" "${report}/partitions/"
    size "image: ${part}" "${product}/${part}.img"
done
# What the build itself has to say about a failure.
for log in error.log verbose.log.gz soong.log; do
    if [ -f "${aosp}/out/${log}" ]; then
        cp "${aosp}/out/${log}" "${report}/"
    fi
done
[ -z "${failed}" ] || { echo "Stopped in: ${failed}" >&2; exit 1; }

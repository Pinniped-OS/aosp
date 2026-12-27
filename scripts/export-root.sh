#!/bin/bash
# Turns a finished build into the seal's Android half, as OCI images the
# factory's Containerfile takes: each partition where Android would mount
# it, and each a layer of its own (pack-layers.py).
#
#   scripts/export-root.sh <aosp-dir> <x86_64|arm64> <repository> <tag>
#
#   <repository>-base:<tag>      system, system_ext, product   (ANDROID)
#   <repository>-hardware:<tag>  vendor, odm                   (ANDROID_HARDWARE)
#   <repository>:<tag>           both
#
# A build of the hardware half alone (build.sh with STELLER_ONLY=hardware)
# gives only the second, to put on a base from elsewhere.
#
# The same thing spikes/android/import-cuttlefish.sh does for a Cuttlefish
# build in the factory, by mounting the partition images. That one has been run;
# this one hasn't, for want of a build.
set -euo pipefail

usage="usage: export-root.sh <aosp-dir> <x86_64|arm64> <repository> <tag>"
aosp="${1:?${usage}}"
arch="${2:?${usage}}"
repo="${3:?${usage}}"
tag="${4:?${usage}}"
here="$(cd "$(dirname "$0")" && pwd)"
out="${aosp}/out/target/product/steller_${arch}"
case "${arch}" in
    x86_64) platform=linux/amd64 ;;
    arm64) platform=linux/arm64 ;;
    *) echo "Unknown architecture ${arch}" >&2; exit 1 ;;
esac

work="$(mktemp -d)"
trap 'sudo rm -rf "${work}"' EXIT
root="${work}/root"
mkdir -p "${root}" "${work}/base" "${work}/hardware"

# Owners, modes and file capabilities exist only inside the images, so the
# tree is read back out of them, as root.
unpack() {
    local img="$1" dest="$2"
    sudo mkdir -p "${dest}" "${work}/mnt"
    # A mounted partition hides what the system image keeps at its mount point.
    sudo find "${dest}" -mindepth 1 -delete
    sudo mount -o loop,ro "${img}" "${work}/mnt"
    sudo cp -a --no-preserve=context "${work}/mnt/." "${dest}/"
    sudo umount "${work}/mnt"
    sudo find "${dest}" -maxdepth 1 -name lost+found -delete
}

# One tar file per partition. SELinux labels are left behind on purpose:
# bootc writes them again from the image's own file contexts. Sorted, and
# with no time later than the build's own, so that the same partition
# gives the same file, and so the same layer, whenever it is exported.
layer() {
    local file="$1"
    shift
    sudo tar --sort=name --numeric-owner --xattrs --xattrs-include='security.capability' \
        --mtime="@${stamp}" --clamp-mtime \
        --pax-option='exthdr.name=%d/PaxHeaders/%f,delete=atime,delete=ctime' \
        -C "${root}" -cf "${file}" "$@"
}

have_base=
if [ -f "${out}/system.img" ]; then
    have_base=1
    unpack "${out}/system.img" "${root}"
fi
parts=()
for part in system_ext product vendor odm; do
    [ -f "${out}/${part}.img" ] || continue
    [ -L "${root}/${part}" ] && continue
    unpack "${out}/${part}.img" "${root}/${part}"
    parts+=("${part}")
done
[ -f "${root}/vendor/build.prop" ] || { echo "No vendor partition in ${out}" >&2; exit 1; }
stamp="$(sudo stat -c %Y "${root}/vendor/build.prop")"

n=10
for part in vendor odm; do
    if [ ! -d "${root}/${part}" ] || [ -z "$(sudo ls -A "${root}/${part}")" ]; then
        continue
    fi
    layer "${work}/hardware/${n}-${part}.tar" "${part}"
    n=$((n + 10))
done
pack() {
    local name="$1"
    shift
    sudo chmod a+r "$@"
    "${here}/pack-layers.py" "${name}" "${platform}" "$@" | docker load >&2
    echo "${name}"
}
pack "${repo}-hardware:${tag}" "${work}"/hardware/*.tar

if [ -n "${have_base}" ]; then
    # The system layer is the root and everything not in a layer of its
    # own. The other partitions' directories stay in it, empty, as the
    # mount points they are.
    excludes=()
    for part in "${parts[@]}"; do
        excludes+=("--exclude=./${part}/*")
    done
    layer "${work}/base/10-system.tar" "${excludes[@]}" .
    n=20
    for part in system_ext product; do
        if [ ! -d "${root}/${part}" ] || [ -L "${root}/${part}" ]; then
            continue
        fi
        layer "${work}/base/${n}-${part}.tar" "${part}"
        n=$((n + 10))
    done
    pack "${repo}-base:${tag}" "${work}"/base/*.tar
    pack "${repo}:${tag}" "${work}"/base/*.tar "${work}"/hardware/*.tar
fi

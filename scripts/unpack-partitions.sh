#!/bin/bash
# Reads a build's partition images back into files, without mounting them:
# as trees, for the Containerfile's image stages, and as one tar file per
# partition, for pack-layers.py.
#
#   scripts/unpack-partitions.sh <image-dir> <out-dir>
#
#   <out-dir>/root/base            the system partition: Android's root
#   <out-dir>/root/parts/<name>/<name>
#                                  system_ext, product, vendor, each under a
#                                  directory of its own, so that a copy of
#                                  that directory's contents brings the
#                                  partition's own top directory with it,
#                                  owner and mode included
#   <out-dir>/layers/base/*.tar    the same, as layers
#   <out-dir>/layers/hardware/*.tar
#
# Runs as root, since the files' owners are the point, and needs
# fsck.erofs (erofs-utils 1.8 or later), simg2img and GNU tar. The images
# are EROFS, as BoardConfigCommon.mk asks for. A build of the hardware half
# alone has no system image, and gives only the vendor partition.
#
# The same steps as the factory's spikes/android/import-cuttlefish.sh,
# which has run them on AOSP's Cuttlefish build.
set -euo pipefail

images="${1:?usage: unpack-partitions.sh <image-dir> <out-dir>}"
out="${2:?usage: unpack-partitions.sh <image-dir> <out-dir>}"
root="${out}/root"
mkdir -p "${root}/parts" "${out}/layers/base" "${out}/layers/hardware"
tmp="$(mktemp -d)"
trap 'rm -rf "${tmp}"' EXIT

extract() {
    local img="$1" dest="$2"
    # Android's sparse format, when the build left it on.
    if [ "$(od -A n -t x1 -N 4 "${img}" | tr -d ' ')" = 3aff26ed ]; then
        simg2img "${img}" "${tmp}/raw.img"
        img="${tmp}/raw.img"
    fi
    mkdir -p "${dest}"
    fsck.erofs --extract="${dest}" --overwrite --xattrs "${img}" > /dev/null
    rm -f "${tmp}/raw.img"
}

# SELinux labels are left behind on purpose: bootc writes them again from
# the image's own file contexts. Sorted, and with no time later than the
# build's own, so that the same partition gives the same file, and so the
# same layer, whenever it is unpacked.
layer() {
    local file="$1" dir="$2"
    shift 2
    tar --sort=name --numeric-owner --xattrs --xattrs-include='security.capability' \
        --mtime="@${stamp}" --clamp-mtime \
        --pax-option='exthdr.name=%d/PaxHeaders/%f,delete=atime,delete=ctime' \
        -C "${dir}" -cf "${file}" "$@"
}

[ -f "${images}/vendor.img" ] || { echo "No vendor.img in ${images}" >&2; exit 1; }
parts=()
for part in system_ext product vendor; do
    [ -f "${images}/${part}.img" ] || continue
    extract "${images}/${part}.img" "${root}/parts/${part}/${part}"
    parts+=("${part}")
done
stamp="$(stat -c %Y "${root}/parts/vendor/vendor/build.prop")"
layer "${out}/layers/hardware/10-vendor.tar" "${root}/parts/vendor" vendor

if [ -f "${images}/system.img" ]; then
    extract "${images}/system.img" "${root}/base"
    # A mounted partition hides what the system image keeps at its mount
    # point, so those directories are left empty, as the mount points they
    # are.
    for part in "${parts[@]}"; do
        if [ -L "${root}/base/${part}" ]; then
            echo "${part} is a partition, but the system image has a link there" >&2
            exit 1
        fi
        mkdir -p "${root}/base/${part}"
        find "${root}/base/${part}" -mindepth 1 -delete
    done
    layer "${out}/layers/base/10-system.tar" "${root}/base" .
    n=20
    for part in system_ext product; do
        [ -d "${root}/parts/${part}" ] || continue
        layer "${out}/layers/base/${n}-${part}.tar" "${root}/parts/${part}" "${part}"
        n=$((n + 10))
    done
fi
du -sh "${root}"/base "${root}"/parts/*/* 2> /dev/null || true

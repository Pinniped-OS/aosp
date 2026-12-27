#!/bin/bash
# Turns a finished build into the seal's Android half: one root tree with
# each partition where Android would mount it, as an OCI image the factory's
# Containerfile takes as ANDROID.
#
#   scripts/export-root.sh <aosp-dir> <x86_64|arm64> <image-name>
#
# The same thing spikes/android/import-cuttlefish.sh does for a Cuttlefish
# build in the factory, for ext4 partition images. Not run yet.
set -euo pipefail

aosp="${1:?usage: export-root.sh <aosp-dir> <x86_64|arm64> <image-name>}"
arch="${2:?which architecture}"
name="${3:?image name}"
out="${aosp}/out/target/product/steller_${arch}"
case "${arch}" in
    x86_64) platform=linux/amd64 ;;
    arm64) platform=linux/arm64 ;;
    *) echo "Unknown architecture ${arch}" >&2; exit 1 ;;
esac

work="$(mktemp -d)"
trap 'sudo rm -rf "${work}"' EXIT
root="${work}/root"
mkdir -p "${root}"

# Owners, modes and file capabilities exist only inside the images, so the
# tree is read back out of them, as root.
unpack() {
    local img="$1" dest="$2"
    [ -f "${img}" ] || return 0
    sudo mkdir -p "${dest}" "${work}/mnt"
    # A mounted partition hides what the system image keeps at its mount point.
    sudo find "${dest}" -mindepth 1 -delete
    sudo mount -o loop,ro "${img}" "${work}/mnt"
    sudo cp -a --no-preserve=context "${work}/mnt/." "${dest}/"
    sudo umount "${work}/mnt"
}
unpack "${out}/system.img" "${root}"
for part in system_ext product vendor odm; do
    [ -L "${root}/${part}" ] && continue
    unpack "${out}/${part}.img" "${root}/${part}"
done

# SELinux labels are left behind on purpose: bootc writes them again from
# the image's own file contexts.
sudo tar --xattrs --xattrs-include='security.capability' --numeric-owner \
    -C "${root}" -cf "${work}/root.tar" .
docker import --platform "${platform}" "${work}/root.tar" "${name}"
echo "${name}"

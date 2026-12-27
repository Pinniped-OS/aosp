# Pinniped OS: the Android base

The AOSP build behind **Steller**, the Pinniped OS variant with an Android
userspace: AOSP's generic system, plus one hardware layer written against
the mainline Linux kernel. It builds the *Android half* of the seal. The
factory adds the kernel, initramfs and bootc and seals the result as a
bootc image.

The design and the evidence for it are in the factory:
[docs/android-seal.md](https://github.com/Pinniped-OS/factory/blob/main/docs/android-seal.md).

## State

**Written, not yet built.** No AOSP checkout has had this in it: a build
needs about 400 GB of disk and nobody has run one. Everything is written
from a working Android 17 device tree (Raspberry Vanilla's
`device/brcm/rpi5`), AOSP's own sources and the factory's spike, and the
parts that can run without AOSP have been run:

| Part | Run? |
|---|---|
| Mesa: configure, compile with the NDK, generate `Android.bp` and APEXes, both architectures | Yes ([mesa/README.md](mesa/README.md)) |
| Mesa built by Soong | No |
| The product (`lunch`, `m`) | No |
| `scripts/sync.sh`, `build.sh` as a whole, `export-root.sh` | No (its layer packing has, in the factory's importer) |
| The Containerfile: the builder image, and from partition images to the seal's images | Yes, the second with Cuttlefish's partitions ([docs/builder.md](docs/builder.md)) |
| The Containerfile's build stage | No |
| The factory's image build, installer and boot test | Yes, with AOSP's Cuttlefish build standing in for this product |

So the first build is the first test, and it will find mistakes here:
module names, policy that doesn't compile, a HAL the framework waits for.
[The testing guide in the factory](https://github.com/Pinniped-OS/factory/blob/main/spikes/android/steller.md)
goes from that build to QEMU and to a machine.

Known gaps, none of which should stop a first boot:

- Bluetooth, sensors and hardware video decoding have no HAL.
- Audio is AOSP's default HAL, not one that knows ALSA UCM.
- The system never suspends (a service holds a wake lock).
- Policy for bootc is added by the factory, to a `userdebug` build
  ([steller/sepolicy](steller/sepolicy/README.md)).
- AOSP's network eBPF loader refuses kernels newer than it knows, so the
  factory pairs this with Fedora 44's kernel, not the current one
  ([patches](patches/README.md)).
- No builder ([docs/builder.md](docs/builder.md)).

Done, for step 1a, means: a `user` build of `steller_x86_64` boots
enforcing in QEMU on Fedora's current kernel, with a picture.

## Layout

This repository is checked out as `device/pinniped` in an AOSP tree.

| Path | What |
|---|---|
| `steller/` | The product: what every Steller device has |
| `steller_x86_64/`, `steller_arm64/` | One board each: the architecture, nothing else |
| `manifests/steller.xml` | What is added to and replaced in AOSP, each pinned to a commit |
| `patches/` | Changes to AOSP's own projects |
| `mesa/` | How Mesa's Android build files are generated |
| `scripts/` | Sync, build, and export the root tree as an image |

There is no kernel, boot image or bootloader here, and no board: a platform
is a kernel, firmware and a kernel command line in the factory.

## Build

As a container build, on a machine with Docker and the disk
([docs/builder.md](docs/builder.md)):

```sh
docker buildx build -f Containerfile --target hardware -t localhost/steller-hardware:a17 .
docker buildx build -f Containerfile --target base     -t localhost/steller-base:a17 .
docker buildx build -f Containerfile --target android  -t localhost/steller:a17 .
```

Or with the scripts it runs, on a host set up for AOSP:

```sh
scripts/sync.sh /srv/aosp
scripts/build.sh /srv/aosp x86_64 userdebug
scripts/export-root.sh /srv/aosp x86_64 localhost/steller a17
```

Either way the result is three images, each partition a layer:
`localhost/steller:a17` and its two halves, `-base` and `-hardware`.
`ONLY=hardware` (`STELLER_ONLY=hardware` for the scripts) builds the second
alone, for a seal on a prebuilt base: [docs/layers.md](docs/layers.md).

`build.sh` generates Mesa's build files for the architecture first. Then,
in the factory, the spike's Containerfile takes the exported image as
`ANDROID` with `PAYLOAD=steller`. AOSP's requirements apply (about 400 GB of
disk and 64 GB of memory), plus what Mesa's generation needs
([docs/builder.md](docs/builder.md)).

## Licence

The device tree derives from Raspberry Vanilla's, which is Apache-2.0, and
its files say so. AOSP is Apache-2.0. This is based on AOSP; it is not a
certified Android device and doesn't ship Google's apps.

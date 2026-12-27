# Pinniped OS: the Android base

The AOSP build behind **Steller**, the Pinniped OS variant with an Android
userspace: AOSP's generic system, plus one hardware layer written against
the mainline Linux kernel. It builds the *Android half* of the seal. The
factory adds the kernel, initramfs and bootc and seals the result as a
bootc image.

The design and the evidence for it are in the factory:
[docs/android-seal.md](https://github.com/Pinniped-OS/factory/blob/main/docs/android-seal.md).

## State

**Nothing here has been synced or built.** This is the first skeleton of
step 1a, written from a working Android 17 device tree (Raspberry Vanilla's
`device/brcm/rpi5`) and the factory's spike. Expect the first build to
correct it. What is known to be missing:

- **Mesa in the build.** Its Android build files can be generated, and
  Mesa compiles for Android with the NDK on both architectures
  ([mesa/README.md](mesa/README.md)). They aren't in the manifest yet, and
  Soong hasn't built them. Intel and Panfrost drivers are still to add.
- Audio, Bluetooth, sensors, health and codecs in the hardware layer.
- Policy: the spike's rules, and a domain for bootc
  ([steller/sepolicy](steller/sepolicy/README.md)).
- The patch to AOSP's network eBPF programs ([patches](patches/README.md)).
- A builder ([docs/builder.md](docs/builder.md)).

Done means: a `user` build of `steller_x86_64` boots enforcing in QEMU on
Fedora's current kernel, with a picture.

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

```sh
scripts/sync.sh /srv/aosp
scripts/build.sh /srv/aosp x86_64 userdebug
scripts/export-root.sh /srv/aosp x86_64 localhost/steller-android:x86_64
```

Then, in the factory, the spike's Containerfile takes that image as
`ANDROID`. AOSP's requirements apply: about 400 GB of disk and 64 GB of
memory.

## Licence

The device tree derives from Raspberry Vanilla's, which is Apache-2.0, and
its files say so. AOSP is Apache-2.0. This is based on AOSP; it is not a
certified Android device and doesn't ship Google's apps.

# Layers

How the Android half of a seal is cut up, so that the parts can come from
different builds and a variant can be made by adding to one.

## Android's seam

Android is already two halves that are allowed to come from different
builds (Treble):

| Half | Partitions | What it is |
|---|---|---|
| Base | `system`, `system_ext`, `product` | The framework and its apps: generic AOSP. Different for a phone, a TV, a car. |
| Hardware | `vendor`, `odm` | This repository's work: Mesa, the HALs, their policy. The same under every base. |

The [Containerfile](../Containerfile) gives each half as an image, with each partition a
layer of its own, and the factory's image build puts a base, a hardware
half and Fedora's kernel side together:

```
<repository>-base:<tag>        ANDROID
<repository>-hardware:<tag>    ANDROID_HARDWARE
```

A layer's digest is that of the partition's files, so a partition that
didn't change is the same layer in the next build: nothing is uploaded or
fetched for it. (AOSP stamps the build's date and number into every
partition's `build.prop`. For a partition to come out the same from a later
build, `BUILD_DATETIME` and `BUILD_NUMBER` have to be set to fixed values.)

The one thing that spans the halves is SELinux's compiled policy, which the
factory's image build makes again from both halves' sources, in seconds.

## A base somebody else built

The base needs none of this repository. AOSP's CI publishes Cuttlefish
builds of the release branch, for a phone and for a car, x86_64 and arm64,
and their base half is generic AOSP. The factory's
`spikes/android/import-cuttlefish.sh` turns one into the same two images.

So a seal can be a prebuilt base and this repository's hardware half:

```sh
docker buildx build -f Containerfile --build-arg ONLY=hardware \
    --target hardware -t localhost/steller-hardware:a17 .
```

That builds the vendor partition and what it needs, not the framework, its
apps or their ahead-of-time compilation, which are most of an AOSP build.
How much smaller it is hasn't been measured, and it still needs the whole
source checked out: Soong reads every build file before it builds any.

What is known and what isn't:

- Putting a base and a hardware half together from separate images, and
  booting the result: done in the factory, with both halves taken from the
  one Cuttlefish build CI has. See the factory's `spikes/android/README.md`.
- A hardware-only build of this tree: not run.
- This tree's hardware half under Cuttlefish's base: not run. The base
  must be of the same Android release as the tree the hardware half is
  built from.

What a prebuilt base costs: the product's own choices for the base don't
apply. `device.mk`'s tablet settings (`PRODUCT_CHARACTERISTICS`, the
large-screen configuration) are in the `product` and `system` partitions,
so a seal on Cuttlefish's phone base has a phone's. Anything of that kind
is added as a layer on top instead.

## Building on a base

What a layer on top of a base can add, with no AOSP build:

| What | Where |
|---|---|
| Apps | `/product/app`, `/product/priv-app` (with their permission lists in `/product/etc/permissions`) |
| Configuration and looks | Runtime resource overlays in `/product/overlay`: Android's own way to change a framework default |
| Properties | `/product/etc/build.prop` |
| A HAL | A vendor APEX in `/vendor/apex` |
| Policy | CIL added to the factory's image build |
| Kernel arguments, firmware | The factory's side |

What it can't: a change to the framework itself, or another form factor.
Android TV and Automotive are other bases, built or imported once each;
the hardware half and the kernel side under them are these same layers.

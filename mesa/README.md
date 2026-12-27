# Mesa for Steller

AOSP's own Mesa builds only the software and virtual drivers. Steller needs
the drivers for real GPUs, built by Android's build system (Soong), which
doesn't run Mesa's own (meson). The files here bridge the two with
[ninja-to-soong](https://github.com/google/ninja-to-soong): Mesa is
configured and built once with the Android NDK, and the result is
translated into an `Android.bp` plus the sources meson generated. Those are
committed to the Mesa tree, and the AOSP build uses them.

This is Raspberry Vanilla's method for the Pi, widened to more drivers and
a second architecture.

| File | What |
|---|---|
| `drivers.sh` | Which drivers, per architecture |
| `build-clc.sh` | Builds Mesa's OpenCL tools for the build host, which the Intel and Panfrost drivers run while they build |
| `gen-ninja.sh` | Configures Mesa with the NDK |
| `project.rs` | The translation, as an external project for ninja-to-soong |
| `apex/` | The vendor APEXes: one for EGL and the Gallium drivers, one per Vulkan driver |
| `generate.sh` | Runs all of it for one architecture |

## What has been run

With Mesa 26.3.3 (the source in Raspberry Vanilla's `android-17.0` fork),
NDK r30 and API level 37:

| | aarch64 | x86_64 |
|---|---|---|
| Configures and builds with the NDK | Yes | Yes |
| Gallium drivers | virgl, softpipe, freedreno, v3d, vc4, lima, etnaviv, panfrost | virgl, softpipe, iris, crocus |
| Vulkan drivers | freedreno (turnip), broadcom (v3dv), panfrost (panvk) | intel (anv), radeon (radv) |
| `Android.bp` generated | Yes, about 15,000 lines | Yes, about 21,000 lines |
| Generated sources | 115 MB | 214 MB |
| Built by Soong, in an AOSP tree | **No** | **No** |

The host tools were built against Ubuntu 24.04's LLVM 20.

What the OpenCL compiler produces is committed with the other generated
sources, so the AOSP build needs neither LLVM nor the host tools. It also
means those files are only as current as the last run of `generate.sh`.

So the drivers compile for Android, and the build files are what the tool
makes of a real build graph. Whether Soong accepts them is not known. The
likely corrections are in `project.rs`: which of Android's libraries and
headers each Mesa library needs is written there by rule, where the
Raspberry Pi project lists them one by one from experience.

## What is missing

- **radeonsi** needs libelf at configure time.
- **llvmpipe** needs LLVM for the target. Software rendering is softpipe,
  which is slow. Enough for a first picture in QEMU, not for use.
- **virtio Vulkan (venus)** needs a protocol subproject from
  freedesktop.org's GitLab.
- **A Mesa repository.** The output has to live somewhere the manifest can
  name. See below.

## The Mesa trees

The two architectures generate different files from the same source, and
define the same module names. Each is its own tree and its own Soong
namespace:

    external/mesa3d-steller-aarch64
    external/mesa3d-steller-x86_64

`steller_arm64` and `steller_x86_64` each add theirs to
`PRODUCT_SOONG_NAMESPACES`. Both trees are the same Mesa release plus that
architecture's `Android.bp`, `meson_generated/` and `apex/`: two branches of
one fork of Mesa. That fork doesn't exist yet, so the manifest doesn't name
it and `device.mk` doesn't list the APEXes.

## Running it

```sh
git clone https://github.com/google/ninja-to-soong && (cd ninja-to-soong && cargo build --release)
mesa/build-clc.sh /srv/aosp/external/mesa3d-steller-x86_64 /srv/mesa-clc
export STELLER_CLC=/srv/mesa-clc/bin
mesa/generate.sh aarch64 /srv/aosp ninja-to-soong
mesa/generate.sh x86_64 /srv/aosp ninja-to-soong
```

Without `STELLER_CLC`, the Intel and Panfrost drivers are left out and the
host needs no LLVM.

Needs Rust, meson, ninja, ccache, pkg-config, bison, flex, glslang,
Python's mako, yaml and packaging; for `build-clc.sh` also LLVM and Clang
development files, libclc, the LLVM SPIR-V translator and SPIRV-Tools; and network access for the NDK and for
Mesa's libdrm and expat subprojects. `<aosp>/external/mesa3d-steller-<arch>`
only has to hold the Mesa source; nothing else of AOSP is read.

Run so far with Raspberry Vanilla's fork of ninja-to-soong, not upstream's.

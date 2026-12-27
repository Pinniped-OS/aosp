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
| `apex/` | The vendor APEXes: one for EGL and the Gallium drivers, one for the Vulkan drivers |
| `generate.sh` | Runs all of it for one architecture |

## Where it sits

The manifest puts the Mesa source at `external/mesa3d-steller` and
ninja-to-soong at `external/rust/ninja-to-soong`. `scripts/build.sh` runs
`generate.sh` before the AOSP build, which writes `Android.bp`,
`meson_generated/` and `apex/` into the Mesa tree. They are not committed
anywhere: about 115 MB (aarch64) or 215 MB (x86_64) of generated sources,
remade in about a quarter of an hour.

The result is for one architecture. `generate.sh` notes which in
`.steller-arch`, and `build.sh` generates again when the other is asked
for. The modules sit in Soong's global namespace, because minigbm's APEX
takes `dri_gbm` and `libgbm_mesa` from here by name.

The Mesa source is Raspberry Vanilla's fork, pinned: Mesa 26.3.3 plus the
build files it generated for the Pi, which `generate.sh` removes. `repo`
will show that tree as modified.

## What has been run

With Mesa 26.3.3, NDK r30, API level 37 and Raspberry Vanilla's fork of
ninja-to-soong, from a clean copy of the source laid out as above:

| | aarch64 | x86_64 |
|---|---|---|
| Configures and builds with the NDK | Yes | Yes |
| Gallium drivers | virgl, softpipe, freedreno, v3d, vc4, lima, etnaviv, panfrost | virgl, softpipe, iris, crocus |
| Vulkan drivers | freedreno (turnip), broadcom (v3dv), panfrost (panvk) | intel (anv), radeon (radv) |
| `Android.bp` and APEX definitions generated | Yes | Yes |
| Built by Soong, in an AOSP tree | **No** | **No** |

The host tools were built against Ubuntu 24.04's LLVM 20.

So the drivers compile for Android, and the build files are what the tool
makes of a real build graph. Whether Soong accepts them is not known. The
likely corrections are in `project.rs`: which of Android's libraries and
headers each Mesa library needs is written there by rule, where the
Raspberry Pi project lists them one by one from experience.

What the OpenCL compiler produces is kept with the other generated
sources, so the AOSP build itself needs neither LLVM nor the host tools.

## Vulkan

Every Vulkan driver is in one APEX, `com.android.hardware.vulkan.mesa`.
Android loads `vulkan.<name>.so` from it, where `<name>` is
`ro.hardware.vulkan`, which the APEX's `.rc` takes from the kernel command
line: `androidboot.hardware.vulkan=<name>`. Without it there is no Vulkan,
and Android renders with GLES. [docs/hardware-layer.md](../docs/hardware-layer.md)
says why it isn't one APEX per driver.

## What is missing

- **radeonsi** needs libelf at configure time, for the target.
- **llvmpipe** needs LLVM for the target. Software rendering is softpipe,
  which is slow, and on a virtio GPU the allocator can't yet make buffers
  for it: in QEMU, use the virgl device.
- **virtio Vulkan (venus)** needs a protocol subproject from
  freedesktop.org's GitLab.

## Running it by hand

```sh
mesa/build-clc.sh /srv/aosp/external/mesa3d-steller /srv/mesa-clc
STELLER_CLC=/srv/mesa-clc/bin mesa/generate.sh x86_64 /srv/aosp
```

Without `STELLER_CLC`, the Intel and Panfrost drivers are left out and the
host needs no LLVM. `<aosp>` only has to hold the two trees named above;
nothing else of AOSP is read. What the host needs is in
[docs/builder.md](../docs/builder.md).

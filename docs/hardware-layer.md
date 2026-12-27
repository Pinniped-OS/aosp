# The hardware layer

One set of HALs for every platform, each a vendor APEX where AOSP or
Raspberry Vanilla packages it as one, all on interfaces the mainline kernel
has. Nothing names a board. What a platform chooses, it chooses on the
kernel command line, from its `kargs.d` file in the factory.

| Part | Choice | State here |
|---|---|---|
| Composer | `drm_hwcomposer` | In the manifest (Raspberry Vanilla's fork, pinned) and `device.mk`. |
| Allocator | minigbm, `gbm_mesa` backend | In the manifest (Raspberry Vanilla's fork, pinned) and `device.mk`. |
| GL and Vulkan | Mesa, translated for Soong: see [mesa/README.md](../mesa/README.md) | In the manifest and `device.mk`; build files generated before each build. radeonsi and llvmpipe still to add. |
| Wi-Fi | AOSP's HAL; `wpa_supplicant` and `hostapd` on nl80211 | In `device.mk` (`steller/wifi`). |
| KeyMint, Gatekeeper | AOSP's software implementations | In `device.mk`. |
| Power, thermal, USB | AOSP's defaults | In `device.mk`. |
| Health | AOSP's default, reading `power_supply` | In `device.mk`. |
| Audio | AOSP's default HAL for now; an ALSA HAL using UCM later | Default in `device.mk`. Candidates for later: Raspberry Vanilla's, BlissOS's. |
| Suspend | None: a service holds a wake lock | In `device.mk` (`steller/suspend_blocker`). |
| Bluetooth | AOSP's Linux Bluetooth HAL | Missing. |
| Sensors | An IIO HAL (GloDroid's) | Missing. |
| Codecs | AOSP's software codecs; V4L2 where the kernel has a decoder | Software only. |
| Telephony, camera | None | Not planned. |

None of it has been built or run: see the README.

## What a platform sets

| Kernel argument | What for |
|---|---|
| `androidboot.hardware.vulkan=<name>` | The Vulkan driver: `intel`, `radeon`, `freedreno`, `broadcom` or `panfrost`. Without it there is no Vulkan and Android renders with GLES. |
| `androidboot.steller.adb_tcp_port=5555` | adb over the network, for testing. |

GL needs no choice: every Gallium driver is in one library and Mesa picks
by the DRM device. Vulkan drivers are one library each, in one APEX, and
Android loads the one named. They are not one APEX each under a shared
name, which is how Cuttlefish packages alternatives: `apexd` stops the boot
when it finds two APEXes of a name and no argument choosing between them,
so every platform would have to choose, even to say none.

Choosing at boot from the DRM driver's name, for a generic PC image, is not
written. Kernel drivers are loaded by the factory's initramfs before
Android starts: Android's init turns the kernel's module loading off.

## Mesa

AOSP's `external/mesa3d` has build files only for the software and virtual
drivers. Steller's Mesa is upstream Mesa configured with the NDK and
translated into Soong files by ninja-to-soong, Raspberry Vanilla's method.
[mesa/README.md](../mesa/README.md) has what runs and what doesn't.

## Two things to settle in QEMU first

Both come from reading the source, not from a run
(`docs/android-seal.md` in the factory, "Graphics"):

- **Software rendering needs a patch to the allocator.** `gbm_mesa` gives
  Mesa the DRM render node for any driver it doesn't know as display-only.
  `virtio-gpu` always has a render node, and software rendering then asks
  it for dumb buffers, which mainline refuses. Treat the software case like
  the display-only one and use the primary node, or use `virgl`.
- **The allocator and the composer both open the primary node.** The
  allocator has to give up DRM master for the composer to take it; the
  composer retries.

Nobody has run this pairing on a kernel without Android's patches. Showing
a picture in QEMU on Fedora's kernel is what step 1a is for.

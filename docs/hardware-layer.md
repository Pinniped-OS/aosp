# The hardware layer

One set of HALs for every platform, each a vendor APEX, all on interfaces
the mainline kernel has. A platform chooses between variants of one kind
with `androidboot.vendor.apex.<name>=<variant>` in its `kargs.d` file in the
factory; a generic UEFI machine chooses at boot from its DRM driver's name.

| Part | Choice | State here |
|---|---|---|
| Composer | `drm_hwcomposer` | In the manifest (Raspberry Vanilla's fork, pinned). In `device.mk`. |
| Allocator | minigbm, `gbm_mesa` backend | In the manifest (Raspberry Vanilla's fork, pinned). In `device.mk`. |
| GL and Vulkan | Mesa: `llvmpipe` and `virgl` first, then `iris`, `radeonsi`, `freedreno`/`turnip`, `v3d`, `panfrost`/`panthor`, `lima` | **Missing.** The first thing to do. |
| Wi-Fi | AOSP's HAL, `wpa_supplicant` on nl80211 | In `device.mk`. |
| KeyMint, Gatekeeper | AOSP's software implementations | In `device.mk`. |
| Power, thermal, USB | AOSP's defaults | In `device.mk`. |
| Audio | An ALSA HAL using UCM | Missing. Candidates: Raspberry Vanilla's, BlissOS's. |
| Bluetooth | AOSP's Linux Bluetooth HAL | Missing. |
| Sensors | An IIO HAL (GloDroid's) | Missing. |
| Health | AOSP's default, reading `power_supply` | Missing. |
| Codecs | ffmpeg in software; V4L2 where the kernel has a decoder | Missing. |
| Telephony, camera | None | Not planned. |

## Mesa

AOSP's `external/mesa3d` has build files only for the software and virtual
drivers. Raspberry Vanilla's fork builds Broadcom's. Steller needs one Mesa
that builds all of the drivers above, as an EGL APEX and a Vulkan APEX with
a variant per driver. Two routes, neither tried:

- Upstream Mesa's own Android build (meson, cross-compiled), which GloDroid
  uses.
- Raspberry Vanilla's route: Mesa's ninja build translated to Soong, with
  more drivers switched on.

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

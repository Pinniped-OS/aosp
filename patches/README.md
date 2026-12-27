# Patches to AOSP

Changes to AOSP's own projects, kept as `git format-patch` files and applied
after a sync, in order, by `scripts/apply-patches.sh`:

    patches/<project path with / as _>/0001-….patch

There are none yet. Expected, from what the spike found:

| Project | Change | Why |
|---|---|---|
| `packages/modules/Connectivity` | Open the kernel version range of the eBPF programs in `bpf/progs/netd.c` to the kernels the factory ships | On Android 17 nothing is offered for a 7.3 kernel, so nothing loads and `netd` aborts |
| `system/sepolicy` | The `neverallow` exception for the root's mounter, if that is the route taken | See `steller/sepolicy/README.md` |

The spike needed no change to `system` beyond these. Keep it that way: a
patch here is a cost paid again at every AOSP release.

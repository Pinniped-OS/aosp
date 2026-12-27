# Policy

Two layers make up Steller's policy.

**Here**, built with the rest of Android: what the hardware layer needs.
These rules are Raspberry Vanilla's for the same HALs (its
`device/brcm/rpi5/sepolicy`), less everything that names a Pi. Raspberry
Vanilla runs permissive, so they have not been proven enforcing by anyone,
and they don't label any GPU's sysfs files (`sysfs_gpu`): expect denials
there, and collect them from a permissive boot.

**In the factory**, added to the built policy as CIL when the image is
assembled (`spikes/android/selinux/` there): what composefs and bootc need.
A type for bootc's object store that every domain may read and execute
through the overlay, the capabilities overlayfs asks of the kernel domain,
Fedora's SELinux users for a disk shared with a Fedora seal, and bootc
running in `su`'s domain.

The second layer belongs here in the end, with a `pinniped_bootc` domain so
a `user` build needs no `su`. Its first two parts break `neverallow` rules
that are checked at build time, and how to carry that exception is still to
decide. Until then the image is assembled from a `userdebug` build.

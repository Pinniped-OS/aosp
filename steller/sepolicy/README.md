# Policy

Empty for now. The spike adds its rules to the built policy afterwards, as
CIL (`spikes/android/selinux/pinniped.cil` in the factory). They belong here
instead, as part of the build:

- a type for bootc's object store, which every domain may read and execute
  through the overlay, and which bootc may write
- the capabilities overlayfs needs from whoever mounts the root, or a domain
  of our own that remounts it after the policy loads
- Fedora's SELinux users, for a disk shared with a Fedora seal
- a `pinniped_bootc` domain, entered only from init's service, so a `user`
  build needs no `su`

The first two break one of Android's `neverallow` rules, which is checked at
build time. How to carry that exception is the first decision to make here.

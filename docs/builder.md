# The builder

An AOSP build needs about 400 GB of disk and 64 GB of memory, and hours.
That is far past GitHub's hosted runners, so `.github/workflows/build.yml`
runs on a self-hosted runner labelled `aosp-builder`. None is registered
yet, and the workflow only starts by hand.

What the runner needs:

- x86_64 Linux, 64 GB of memory or more, 500 GB of disk that persists
  between runs (the checkout and `out/` are reused)
- AOSP's build packages, `repo`, `docker`, and `sudo` for unpacking images
- network access to `android.googlesource.com` and `github.com`

What a run does: `scripts/sync.sh`, `scripts/build.sh` for each
architecture, `scripts/export-root.sh`. Pushing and signing the result is
not written: the Android half should go to the registry signed with the
factory's key, and the factory's lane should verify it before adding the
Linux half.

Both architectures are built on the x86_64 host; AOSP cross-compiles.

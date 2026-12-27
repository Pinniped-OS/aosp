# The builder

An AOSP build needs about 400 GB of disk and 64 GB of memory, and hours.
That is far past GitHub's hosted runners, so `.github/workflows/build.yml`
runs on a self-hosted runner labelled `aosp-builder`. None is registered
yet, and the workflow only starts by hand.

What the runner needs:

- x86_64 Linux, 64 GB of memory or more, 500 GB of disk that persists
  between runs (the checkout and `out/` are reused)
- AOSP's build packages, `repo`, `docker`, and `sudo` for unpacking images
- what Mesa's generation needs, below
- network access to `android.googlesource.com`, `github.com`,
  `dl.google.com` (the NDK), `crates.io`, and for Mesa's libdrm and expat
  subprojects `dri.freedesktop.org` and `wrapdb.mesonbuild.com`

What a run does: `scripts/sync.sh`, `scripts/build.sh` for each
architecture, `scripts/export-root.sh`. Pushing and signing the result is
not written: the Android half should go to the registry signed with the
factory's key, and the factory's lane should verify it before adding the
Linux half.

Both architectures are built on the x86_64 host; AOSP cross-compiles.

## For Mesa

`scripts/build.sh` configures and compiles Mesa with the Android NDK before
the AOSP build, to generate its build files ([mesa/README.md](../mesa/README.md)).
On Ubuntu 24.04 that has run with:

```sh
sudo apt-get install -y ninja-build ccache pkg-config bison flex glslang-tools \
    python3-mako python3-yaml python3-packaging python3-pip \
    llvm-20-dev libclang-20-dev libclang-cpp20-dev libclc-20-dev \
    libllvmspirvlib-20-dev spirv-tools libelf-dev libzstd-dev zlib1g-dev \
    libdrm-dev libexpat1-dev
pip install --user meson        # 1.13 here; Ubuntu's own is too old for Mesa
```

and a current Rust from rustup (1.100 here). The LLVM packages are only for
the Intel and Panfrost drivers: `STELLER_NO_CLC=1` does without both.

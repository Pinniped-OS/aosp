# The builder

An AOSP build needs about 400 GB of disk and 64 GB of memory, and hours.
That is far past GitHub's hosted runners, so it needs a machine of the
project's own. What runs on it is a container build: the
[Containerfile](../Containerfile) goes from a clean machine to the seal's
Android half as images, and the machine needs nothing but Docker.

```sh
docker buildx build -f Containerfile --target hardware -t localhost/steller-hardware:a17 .
docker buildx build -f Containerfile --target base     -t localhost/steller-base:a17 .
docker buildx build -f Containerfile --target android  -t localhost/steller:a17 .
```

The build runs once, for the first of these; the others are further
exports of it. `--build-arg ARCH=arm64` builds the other architecture, on
the same x86_64 machine: AOSP cross-compiles. `--build-arg ONLY=hardware`
builds the vendor partition alone ([layers.md](layers.md)).

## What BuildKit does here, and doesn't

| Stage | What it is |
|---|---|
| `builder` | Ubuntu 24.04 with AOSP's and Mesa's host packages, Meson, Rust and `repo`. An ordinary cached image layer. |
| `build` | One step: `repo sync`, Mesa's generation, `m`. The checkout and `out/` are in a **cache mount** (`steller-aosp`), not in any layer. |
| `export` | Reads the partition images back into files, without mounting them. |
| `hardware`, `base`, `android` | The images: a partition a layer. |
| `layers` | The same partitions as tar files, for `scripts/pack-layers.py`. |

The cache mount is what makes a second build short: the checkout is there,
and `out/` holds everything compiled, so AOSP's own build does only what
changed. It is all the caching an AOSP build gets from BuildKit:

- **It doesn't leave the machine.** Cache mounts aren't part of an image
  and can't be pushed to a registry or exported with `--cache-to`. A second
  builder starts from nothing. That is why this is a machine of the
  project's own and not any runner with Docker.
- **It isn't cut up.** AOSP's build is one graph, and to BuildKit one step.
  What can be built apart is the hardware half (`ONLY=hardware`).
- **BuildKit will delete it unless told not to.** Its garbage collection
  treats a cache mount as cache like any other, and 400 GB is past any
  default limit. On the builder, turn it off for the Docker daemon
  (`"builder": {"gc": {"enabled": false}}` in `/etc/docker/daemon.json`),
  and never run `docker builder prune` there.
- **It is where Docker keeps its data.** `/var/lib/docker` has to be on the
  disk with the 500 GB.

Two builds take turns in the checkout (`sharing=locked`), so the two
architectures can be started together and run one after the other.

The build step runs again when this repository's files or a build argument
change, and not otherwise: BuildKit doesn't know that AOSP moved. `sync.sh`
pins AOSP's release tag, so that is what one wants; to fetch and build
again with nothing changed here, add `--no-cache-filter build`.
`--build-arg SYNC=no` builds what the cache has without fetching.

If the build stops on "too many open files", raise the limit for the
build: `--ulimit nofile=1048576:1048576`.

## What has run

On a sandbox with no room for AOSP:

- The `builder` stage builds, and Mesa's host tools (`mesa/build-clc.sh`)
  build inside it: its package list is enough for Mesa's side.
- Everything from `export` on, with AOSP's Cuttlefish build's partition
  images given as `PARTITIONS`. The `android` image has the same files,
  owners, modes and sizes as the factory's importer makes from that build,
  for the four partitions handled here, and the `layers` target's vendor,
  system_ext and product tar files are the importer's, byte for byte.

The `build` stage has run only as far as `repo init`, which stopped on the
sandbox's network: no `repo sync`, no `m`. Whether AOSP's own
package list in `builder` is complete, and whether the build is content to
run as root in a container, the first build will say.

## Measuring

Nobody knows yet what a build of the hardware half alone costs, and that
decides what the builder has to be. `.github/workflows/measure.yml` finds
out, on a GitHub-hosted larger runner: it syncs, builds
(`scripts/measure.sh`), and reports each phase's time, the peak of disk
and memory, and what each part of the tree takes, in the run's summary. A
run that fails or is cut off at six hours still reports how far it got.
The partition images and logs are kept as an artifact for a week.

A larger runner is made by an owner of the organization (Settings,
Actions, Runners, New GitHub-hosted runner) and billed by the minute; the
workflow takes its label. For the first run, the largest disk on offer and
64 GB of memory or more: the point is to find out how much less would do.

## The workflow

`.github/workflows/build.yml` runs the same commands on a self-hosted
runner labelled `aosp-builder`. None is registered yet, and the workflow
only starts by hand. The runner needs:

- x86_64 Linux, 64 GB of memory or more, 500 GB of disk that persists
  between runs, under Docker's data directory
- Docker with buildx, garbage collection off as above
- network access to `android.googlesource.com`, `gerrit.googlesource.com`
  (`repo` itself), `github.com`,
  `dl.google.com` (the NDK), `static.rust-lang.org`, `crates.io`,
  `pypi.org`, `storage.googleapis.com` (`repo`), Ubuntu's and Fedora's
  package mirrors, and for Mesa's libdrm and expat subprojects
  `dri.freedesktop.org` and `wrapdb.mesonbuild.com`

Pushing and signing the result is not written: the Android half should go
to the registry signed with the factory's key, and the factory's lane
should verify it before adding the Linux half.

## Without a container

The scripts the Containerfile runs work on a host too: `scripts/sync.sh`,
`scripts/build.sh`, then `scripts/export-root.sh`, which mounts the
partition images and so needs `sudo`. The host then needs AOSP's build
packages, `repo`, and what Mesa's generation needs, below.

## For Mesa

`scripts/build.sh` configures and compiles Mesa with the Android NDK before
the AOSP build, to generate its build files ([mesa/README.md](../mesa/README.md)).
On Ubuntu 24.04 that has run with:

```sh
sudo apt-get install -y ninja-build ccache pkg-config bison flex glslang-tools wget gettext-base \
    python3-mako python3-yaml python3-packaging python3-pip \
    llvm-20-dev libclang-20-dev libclang-cpp20-dev libclc-20-dev \
    libllvmspirvlib-20-dev spirv-tools libelf-dev libzstd-dev zlib1g-dev \
    libdrm-dev libexpat1-dev
pip install --user meson        # 1.13 here; Ubuntu's own is too old for Mesa
```

and a current Rust from rustup (1.100 here). The LLVM packages are only for
the Intel and Panfrost drivers: `STELLER_NO_CLC=1` does without both.

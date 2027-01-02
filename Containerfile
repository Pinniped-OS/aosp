# syntax=docker/dockerfile:1
# The builder: an AOSP build of Steller in a container build, from a clean
# machine to the seal's Android half as images.
#
#   docker buildx build --target hardware -t localhost/steller-hardware:a17 .
#   docker buildx build --target base     -t localhost/steller-base:a17 .
#   docker buildx build --target android  -t localhost/steller:a17 .
#
# The second and third cost nothing more: the build ran for the first.
#
# The checkout (about 150 GB) and out/ (about 250 GB) live in a cache mount,
# never in a layer, so the next build finds them and does only what changed.
# That is all the caching there is, and it is the builder's own: a cache
# mount isn't pushed to a registry, and a second builder starts from
# nothing. See docs/builder.md, also for keeping BuildKit from deleting it.
#
# Build arguments:
#   ARCH            x86_64 (default) or arm64. Both are built on x86_64.
#   VARIANT         userdebug (default) or user
#   ONLY            hardware: build the vendor partition alone, for the
#                   hardware target, on a base from elsewhere (docs/layers.md)
#   SYNC            no: don't fetch AOSP again, build what the cache has
#   AOSP_TAG        the AOSP release tag, when not sync.sh's
#   BUILD_DATETIME, BUILD_NUMBER
#                   fixed values, so that a partition nothing changed in is
#                   the same layer in the next build
#   PARTITIONS      an image holding /partitions/*.img, to export a build
#                   made elsewhere without building here
#
# Run: the builder image, Mesa's host tools in it, and everything from the
# partition images on, with AOSP's Cuttlefish build's as PARTITIONS.
# Not run: the build stage. Nothing here has built AOSP.

ARG UBUNTU=docker.io/library/ubuntu:24.04
ARG FEDORA=quay.io/fedora/fedora:44
ARG PARTITIONS=build

# --- what an AOSP build and Mesa's generation need on the host ----------------
FROM ${UBUNTU} AS builder
ENV DEBIAN_FRONTEND=noninteractive
# AOSP's own list for Ubuntu, then Mesa's (docs/builder.md). The LLVM
# packages are for the Intel and Panfrost drivers' host tools.
RUN apt-get update && apt-get install -y --no-install-recommends \
        bison build-essential ca-certificates curl flex fontconfig gettext-base git gnupg \
        lib32z1-dev libc6-dev-i386 libgl1-mesa-dev libx11-dev libxml2-utils \
        openssh-client python3 python-is-python3 rsync unzip x11proto-core-dev \
        wget xsltproc zip zlib1g-dev \
        glslang-tools libclang-20-dev libclang-cpp20-dev libclc-20-dev \
        libdrm-dev libelf-dev libexpat1-dev libllvmspirvlib-20-dev libzstd-dev \
        llvm-20-dev ninja-build pkg-config python3-mako python3-packaging \
        python3-pip python3-yaml spirv-tools \
    && rm -rf /var/lib/apt/lists/*
# Ubuntu's Meson is too old for Mesa, and its Rust for ninja-to-soong.
ARG MESON_VERSION=1.13.1
ARG RUST_VERSION=1.100.1
ENV RUSTUP_HOME=/opt/rust CARGO_HOME=/opt/rust PATH=/opt/rust/bin:${PATH}
RUN pip install --break-system-packages "meson==${MESON_VERSION}" \
    && curl -sSf -o /tmp/rustup-init \
        https://static.rust-lang.org/rustup/dist/x86_64-unknown-linux-gnu/rustup-init \
    && chmod +x /tmp/rustup-init \
    && /tmp/rustup-init -y --no-modify-path --profile minimal --default-toolchain "${RUST_VERSION}" \
    && rm /tmp/rustup-init \
    && curl -sSf -o /usr/local/bin/repo https://storage.googleapis.com/git-repo-downloads/repo \
    && chmod +x /usr/local/bin/repo \
    && git config --system user.name "Steller builder" \
    && git config --system user.email builder@localhost \
    && git config --system color.ui false \
    && git config --system --add safe.directory '*'

# --- the build ----------------------------------------------------------------
# One step, hours long the first time. sharing=locked: two builds, such as
# the two architectures, take turns in the one checkout.
FROM builder AS build
ARG ARCH=x86_64
ARG VARIANT=userdebug
ARG ONLY=
ARG SYNC=yes
ARG AOSP_TAG=
ARG BUILD_DATETIME=
ARG BUILD_NUMBER=
COPY . /steller
RUN --mount=type=cache,id=steller-aosp,target=/aosp,sharing=locked \
    ARCH="${ARCH}" VARIANT="${VARIANT}" ONLY="${ONLY}" SYNC="${SYNC}" AOSP_TAG="${AOSP_TAG}" \
    BUILD_DATETIME="${BUILD_DATETIME}" BUILD_NUMBER="${BUILD_NUMBER}" \
    /steller/scripts/container-build.sh

FROM ${PARTITIONS} AS partitions

# --- from partition images to files -------------------------------------------
# Fedora for its erofs-utils: the factory's importer runs the same steps
# with it.
FROM ${FEDORA} AS export
RUN dnf -y install android-tools erofs-utils tar && dnf clean all
COPY scripts/unpack-partitions.sh /usr/local/bin/
RUN --mount=type=bind,from=partitions,source=/partitions,target=/partitions \
    unpack-partitions.sh /partitions /export

# --- the images ---------------------------------------------------------------
# A partition is a layer. --link: no layer depends on the ones under it.

# ANDROID_HARDWARE for the factory's image build.
FROM scratch AS hardware
COPY --link --from=export /export/root/parts/vendor/ /

# ANDROID for the factory's image build, when ANDROID_HARDWARE is given too.
FROM scratch AS base
COPY --link --from=export /export/root/base/ /
COPY --link --from=export /export/root/parts/system_ext/ /
COPY --link --from=export /export/root/parts/product/ /

# Both halves: ANDROID on its own.
FROM base AS android
COPY --link --from=export /export/root/parts/vendor/ /

# The partitions as tar files, for scripts/pack-layers.py, whose layers are
# those files exactly:
#   docker buildx build -f Containerfile --target layers --output type=local,dest=layers .
FROM scratch AS layers
COPY --from=export /export/layers/ /

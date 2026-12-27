# shellcheck shell=bash disable=SC2034
# Which Mesa drivers Steller builds for an architecture. Sourced by
# gen-ninja.sh; project.rs lists the matching Vulkan libraries.
#
# virgl and softpipe are for QEMU and for machines with no driver of their
# own. LLVM is off, so there is no llvmpipe.
#
# STELLER_CLC=1 adds the drivers whose build runs Mesa's OpenCL compiler
# (Intel and Panfrost). They need mesa_clc and vtn_bindgen2, built for the
# build host from the same Mesa source, on PATH.
steller_drivers() {
    CLC_OPTIONS=()
    case "$1" in
        aarch64)
            GALLIUM=virgl,softpipe,freedreno,v3d,vc4,lima,etnaviv
            VULKAN=freedreno,broadcom
            if [ -n "${STELLER_CLC:-}" ]; then
                GALLIUM+=,panfrost
                VULKAN+=,panfrost
            fi
            ;;
        x86_64)
            GALLIUM=virgl,softpipe
            VULKAN=amd
            if [ -n "${STELLER_CLC:-}" ]; then
                GALLIUM+=,iris,crocus
                VULKAN+=,intel
            fi
            ;;
        *)
            echo "No driver set for $1" >&2
            return 1
            ;;
    esac
    if [ -n "${STELLER_CLC:-}" ]; then
        CLC_OPTIONS=(-Dmesa-clc=system -Dprecomp-compiler=system)
    fi
}

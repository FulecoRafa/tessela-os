#!/bin/sh
# tessela-os: builds the image, and an installer ISO of it.
#
#   ./build.sh sources       git archives of tessela and adwaita-shell into build/src
#   ./build.sh image         sources, then the image (podman, or docker)
#   ./build.sh iso           an Anaconda ISO of the image (Linux, root podman; see below)
#
# Environment (defaults in brackets):
#   TESSELA, TESSELA_REF               checkout and revision     [../tessela, HEAD]
#   ADWAITA_SHELL, ADWAITA_SHELL_REF   checkout and revision     [../adwaita-shell, HEAD]
#   BASE_IMAGE, BASE_TAG               [ghcr.io/ublue-os/bazzite-gnome, stable]
#                                      NVIDIA: BASE_IMAGE=ghcr.io/ublue-os/bazzite-gnome-nvidia-open
#   IMAGE, TAG                         what to call it           [ghcr.io/fulecorafa/tessela-os, latest]
#   ENGINE                             podman or docker          [podman if installed]
#   BUILD_ARGS                         more arguments for `build` (e.g. --build-arg RPMBUILD_OPTS=)
#
# Only committed work goes in: the sources are `git archive`s of the
# revisions, not of the working trees.
set -eu

here=$(cd "$(dirname "$0")" && pwd)
TESSELA=${TESSELA:-$here/../tessela}
TESSELA_REF=${TESSELA_REF:-HEAD}
ADWAITA_SHELL=${ADWAITA_SHELL:-$here/../adwaita-shell}
ADWAITA_SHELL_REF=${ADWAITA_SHELL_REF:-HEAD}
BASE_IMAGE=${BASE_IMAGE:-ghcr.io/ublue-os/bazzite-gnome}
BASE_TAG=${BASE_TAG:-stable}
IMAGE=${IMAGE:-ghcr.io/fulecorafa/tessela-os}
TAG=${TAG:-latest}
ENGINE=${ENGINE:-$(command -v podman > /dev/null 2>&1 && echo podman || echo docker)}
src=$here/build/src

# `sudo ./build.sh` runs git as root on checkouts the user owns, which git
# refuses ("dubious ownership") unless the directory is marked safe.
git() { command git -c safe.directory='*' "$@"; }

sources() {
    rm -rf "$src"
    mkdir -p "$src"
    for repo in "tessela:$TESSELA:$TESSELA_REF" "adwaita-shell:$ADWAITA_SHELL:$ADWAITA_SHELL_REF"; do
        name=${repo%%:*}; rest=${repo#*:}; dir=${rest%:*}; ref=${rest##*:}
        commit=$(git -C "$dir" rev-parse --verify "$ref^{commit}")
        if [ "$ref" = HEAD ] && [ -n "$(git -C "$dir" status --porcelain --untracked-files=no)" ]; then
            echo "warning: $dir has uncommitted changes; they are not in the image" >&2
        fi
        git -C "$dir" archive --format=tar --prefix="$name/" -o "$src/$name.tar" "$commit"
        echo "$name $(git -C "$dir" log -1 --format='%h %s' "$commit")"
        eval "$(echo "$name" | tr a-z- A-Z_)_COMMIT=$commit"
    done
    printf 'TESSELA_COMMIT=%s\nADWAITA_SHELL_COMMIT=%s\n' "$TESSELA_COMMIT" "$ADWAITA_SHELL_COMMIT" > "$src/commits"
}

image() {
    sources
    # The name the installed system follows for updates (bootc switch / upgrade).
    ref=ostree-unverified-registry:$IMAGE:$TAG
    # shellcheck disable=SC2086
    "$ENGINE" build \
        --build-arg BASE_IMAGE="$BASE_IMAGE" \
        --build-arg BASE_TAG="$BASE_TAG" \
        --build-arg IMAGE_NAME="$(basename "$IMAGE")" \
        --build-arg IMAGE_VENDOR="$(basename "$(dirname "$IMAGE")")" \
        --build-arg IMAGE_REF="$ref" \
        --build-arg TESSELA_COMMIT="$TESSELA_COMMIT" \
        --build-arg ADWAITA_SHELL_COMMIT="$ADWAITA_SHELL_COMMIT" \
        ${BUILD_ARGS:-} \
        -t "$IMAGE:$TAG" -f "$here/Containerfile" "$here"
}

# bootc-image-builder reads the image from root's container storage: build it
# with `sudo ./build.sh image`, or `sudo podman pull` it from the registry.
iso() {
    out=$here/build/iso
    mkdir -p "$out"
    sed "s|@IMAGE@|$IMAGE:$TAG|g" "$here/disk_config/iso.toml.in" > "$out/iso.toml"
    sudo podman run --rm --privileged --pull=newer \
        --security-opt label=type:unconfined_t \
        -v "$out/iso.toml:/config.toml:ro" \
        -v "$out:/output" \
        -v /var/lib/containers/storage:/var/lib/containers/storage \
        quay.io/centos-bootc/bootc-image-builder:latest \
        --type anaconda-iso --rootfs btrfs --use-librepo=True \
        "$IMAGE:$TAG"
    echo "$out/bootiso/install.iso"
}

case ${1:-} in
    sources) sources ;;
    image) image ;;
    iso) iso ;;
    *) sed -n '2,20p' "$0" | sed 's/^# \{0,1\}//'; exit 2 ;;
esac

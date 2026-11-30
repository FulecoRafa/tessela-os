# tessela-os: Bazzite (GNOME) with the Tessela desktop as a second session.
# GDM lists "GNOME" as before and "Tessela": Hyprland with adwaita-shell.
#
#   ./build.sh image          (writes build/src first; see build.sh)
#
# Stage 1 builds the tessela and adwaita-shell RPMs from their own specs, on
# the base image itself, so they link against exactly the Fedora the image
# ships. Stage 2 installs them, Hyprland and the session's files on top.

ARG BASE_IMAGE=ghcr.io/ublue-os/bazzite-gnome
ARG BASE_TAG=stable

# --- RPMs ---------------------------------------------------------------------
FROM ${BASE_IMAGE}:${BASE_TAG} AS rpms

# The specs' %check runs the whole workspace's tests; tessela's own CI covers
# them, so the image skips them by default (RPMBUILD_OPTS= to run them).
ARG RPMBUILD_OPTS="--without check"
# tessela's release profile asks for fat LTO. Its link of `tessela` was
# OOM-killed in an 8G VM, even without debug info, so the image uses thin.
# CARGO_LTO=fat restores the profile's setting on a machine with more memory.
ARG CARGO_LTO=thin

# On bootc bases /root is a link to /var/roothome, which the image doesn't
# have (Bazzite's /var is empty), so nothing can be made under /root: not even
# a cache mount's target. HOME moves rpmbuild's %_topdir and cargo's home.
ENV HOME=/build
RUN mkdir -p /build

RUN --mount=type=cache,dst=/var/cache/libdnf5 \
    dnf5 -y install rpm-build dnf5-plugins git-core cargo xz curl tar

# build/src holds `git archive`s of the two repositories (build.sh sources).
# Their make-sources.sh scripts read from a git repository, so each archive
# becomes a one-commit snapshot of exactly what was archived (-f: the tree is
# the archive, nothing in it is to be ignored).
COPY build/src /src
RUN cd /src && tar -xf tessela.tar && tar -xf adwaita-shell.tar && \
    for r in tessela adwaita-shell; do \
        git -C "$r" init -q && git -C "$r" add -A -f && \
        git -C "$r" -c user.name=tessela-os -c user.email=build@localhost commit -qm snapshot; \
    done

RUN --mount=type=cache,dst=/var/cache/libdnf5 \
    dnf5 -y builddep /src/tessela/packaging/rpm/tessela.spec \
                     /src/adwaita-shell/packaging/rpm/adwaita-shell.spec

# Sources for rpmbuild: the archives, every crate vendored, the icon font.
RUN --mount=type=cache,dst=/build/.cargo/registry \
    /src/tessela/packaging/rpm/make-sources.sh /build/rpmbuild/SOURCES && \
    TESSELA=/src/tessela /src/adwaita-shell/packaging/rpm/make-sources.sh /build/rpmbuild/SOURCES

# No debug info: the image doesn't ship the -debuginfo packages, and it
# makes the final link heavier. The build trees (cargo targets,
# gigabytes) are removed in the layer that makes them; only RPMS is kept.
RUN for spec in /src/tessela/packaging/rpm/tessela.spec \
                /src/adwaita-shell/packaging/rpm/adwaita-shell.spec; do \
        CARGO_PROFILE_RPM_LTO=$CARGO_LTO rpmbuild -bb $RPMBUILD_OPTS \
            --define 'rustflags_debuginfo 0' --define 'debug_package %{nil}' \
            "$spec" || exit 1; \
    done && \
    rm -rf /build/rpmbuild/BUILD /build/rpmbuild/BUILDROOT

# --- the build scripts and the files copied to / --------------------------------
FROM scratch AS ctx
COPY build_files /build_files
COPY system_files /system_files

# --- the image -------------------------------------------------------------------
FROM ${BASE_IMAGE}:${BASE_TAG}

# What the image says it is (image-info.json, labels); build.sh passes them.
ARG IMAGE_NAME=tessela-os
ARG IMAGE_VENDOR=fulecorafa
ARG IMAGE_REF=ostree-unverified-registry:ghcr.io/fulecorafa/tessela-os
ARG TESSELA_COMMIT=unknown
ARG ADWAITA_SHELL_COMMIT=unknown

LABEL org.opencontainers.image.title="${IMAGE_NAME}" \
      org.opencontainers.image.description="Bazzite (GNOME) with the Tessela desktop (Hyprland + adwaita-shell) as a second session" \
      io.github.fulecorafa.tessela.commit="${TESSELA_COMMIT}" \
      io.github.fulecorafa.adwaita-shell.commit="${ADWAITA_SHELL_COMMIT}" \
      containers.bootc="1"

RUN --mount=type=bind,from=ctx,src=/,dst=/ctx \
    --mount=type=bind,from=rpms,src=/build/rpmbuild/RPMS,dst=/rpms \
    --mount=type=cache,dst=/var/cache \
    --mount=type=cache,dst=/var/log \
    --mount=type=tmpfs,dst=/tmp \
    IMAGE_NAME="${IMAGE_NAME}" IMAGE_VENDOR="${IMAGE_VENDOR}" IMAGE_REF="${IMAGE_REF}" \
    /ctx/build_files/build.sh

RUN bootc container lint

#!/bin/bash
# Runs inside the image build (Containerfile, last stage): adds the Tessela
# desktop to the base image. /ctx has build_files/ and system_files/, /rpms
# the RPMs of the first stage.
set -euxo pipefail

fedora=$(rpm -E %fedora)

# Hyprland left Fedora's repositories in Fedora 43. sdegler/hyprland carries
# it and its tools (cloned from solopasha's, which stopped at 0.49).
copr=/etc/yum.repos.d/_copr_sdegler-hyprland.repo
curl -fsSL -o "$copr" \
    "https://copr.fedorainfracloud.org/coprs/sdegler/hyprland/repo/fedora-${fedora}/sdegler-hyprland-fedora-${fedora}.repo"

mapfile -t rpms < <(find /rpms -name '*.rpm' \
    ! -name '*-debuginfo-*' ! -name '*-debugsource-*' ! -name '*.src.rpm')

packages=(
    "${rpms[@]}"                       # tessela, adwaita-shell
    # The compositor and its pieces (COPR)
    hyprland
    hyprlock                           # lock screen (hypridle runs it)
    hypridle
    hyprpolkitagent                    # GNOME's agent lives in gnome-shell
    hyprshutdown
    xdg-desktop-portal-hyprland        # screen sharing, screenshots
    xdg-desktop-portal-gtk             # file chooser for the hyprland portal
    # adwaita-shell does not draw notification popups yet (NEEDS.md)
    mako
    # What the config binds
    fuzzel grim slurp wl-clipboard playerctl
    hyprpaper                          # the wallpaper (libexec/tessela-os/wallpaper)
    cliphist                           # clipboard history, SUPER+SHIFT+V
    # What adwaita-services runs that Bazzite lacks
    brightnessctl cascadia-mono-fonts
)

# The rest of what adwaita-services runs is in the base, and must not be asked
# for by name: Bazzite replaces bluez and wireplumber with Terra's builds
# (terra-bluez, terra-wireplumber), and `dnf install bluez` would bring back
# Fedora's, which conflict. Checked by capability, so a base without them
# fails here.
rpm -q --whatprovides pipewire-utils wireplumber NetworkManager bluez
# The session's scripts (libexec/tessela-os) use these from the base.
rpm -q jq zenity python3 glib2

dnf5 -y install "${packages[@]}"

# Off from here: Hyprland comes with the next image, not with a dnf on the
# installed system. `rpm-ostree install` with --enablerepo still finds it.
sed -i 's/^enabled=1/enabled=0/' "$copr"

# adwaita-shell's theme asks for "CaskaydiaCove Nerd Font", which Fedora does
# not ship. Pinned, and checked.
nerd_fonts=v3.4.0
nerd_sha256=804b3d311665a059140466fe142cc76cf14ef0695b7c4d3a174f7f8fba46b6e3
curl -fsSL -o /tmp/CascadiaCode.tar.xz \
    "https://github.com/ryanoasis/nerd-fonts/releases/download/${nerd_fonts}/CascadiaCode.tar.xz"
echo "${nerd_sha256}  /tmp/CascadiaCode.tar.xz" | sha256sum -c -
install -d /usr/share/fonts/caskaydia-cove-nerd
tar -xJf /tmp/CascadiaCode.tar.xz -C /usr/share/fonts/caskaydia-cove-nerd --wildcards 'CaskaydiaCoveNerdFont-*.ttf'
fc-cache -f /usr/share/fonts/caskaydia-cove-nerd

# The session's files: tessela-session, the GDM entry, the user target, the
# Hyprland config.
cp -a /ctx/system_files/. /

# GDM would also list Hyprland's own entry, which starts it with a generated
# config and none of the desktop. The Tessela entry is the one to use.
rm -f /usr/share/wayland-sessions/hyprland.desktop /usr/share/wayland-sessions/hyprland-uwsm.desktop

# Bazzite's tools (ujust, the rebase and rollback helpers) read which image
# this is from image-info.json.
info=/usr/share/ublue-os/image-info.json
if [ -f "$info" ]; then
    python3 -I - "$info" <<'EOF'
import json, os, sys
path = sys.argv[1]
with open(path) as f:
    info = json.load(f)
info["image-name"] = os.environ["IMAGE_NAME"]
info["image-vendor"] = os.environ["IMAGE_VENDOR"]
info["image-ref"] = os.environ["IMAGE_REF"]
with open(path, "w") as f:
    json.dump(info, f, indent=2)
    f.write("\n")
EOF
fi

# GRUB names each deployment "<PRETTY_NAME> (ostree:N)", so with Bazzite's
# "Bazzite" every entry looks alike. The version tells a new image from the
# rollback. Only PRETTY_NAME changes: ID, NAME and VARIANT_ID stay Bazzite's,
# which its scripts and ujust go by. Takes effect on the next deployment.
os_version=$(. /usr/lib/os-release && echo "${OSTREE_VERSION:-$VERSION_ID}")
sed -i "s/^PRETTY_NAME=.*/PRETTY_NAME=\"Tessela OS ${os_version}\"/" /usr/lib/os-release
grep -qx "PRETTY_NAME=\"Tessela OS ${os_version}\"" /usr/lib/os-release

# Tailscale and Bonjour (mDNS) come with Bazzite. avahi-daemon is already on,
# nsswitch already has mdns4_minimal, and the FedoraWorkstation zone already
# opens UDP 5353. tailscaled ships off, so it is turned on here; logging in is
# still `sudo tailscale up` on the installed system. rpm -q fails the build if
# a new base drops one of them.
rpm -q tailscale avahi nss-mdns
systemctl enable tailscaled.service avahi-daemon.service

# Nothing else is enabled: adwaita-shell, the polkit agent and the rest start from
# tessela-session.target, which only the Tessela session starts. Enabling
# them for graphical-session.target would start them under GNOME too.

# The Hyprland config parses (Lua, no display needed). Hyprland refuses root
# and wants XDG_RUNTIME_DIR; as root with --i-am-really-stupid it segfaults.
# `nobody` already exists, so the check adds no user to the image.
rt=$(mktemp -d)
chown nobody: "$rt"
chmod 700 "$rt"
runuser -u nobody -- env XDG_RUNTIME_DIR="$rt" HOME="$rt" \
    Hyprland --verify-config --config /usr/share/tessela-os/hypr/hyprland.lua
rm -rf "$rt"

# dnf leaves its lock directory in /run, which bootc container lint flags.
rm -rf /run/dnf

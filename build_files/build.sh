#!/bin/bash

set -ouex pipefail

# dnf -y remove gnome-shell 
# dnf -y install pipewire xdg-desktop-portal-wlr
dnf -y install xdg-desktop-portal-wlr

## DNF5 Speedup
sed -i '/^\[main\]/a max_parallel_downloads=10' /etc/dnf/dnf.conf

## System apps
dnf -y install libvirt virt-manager qemu-kvm flatpak-builder wlr-randr iotop sysstat lxqt-openssh-askpass lxpolkit parallel just seahorse android-tools iperf3 ktls-utils podman-compose

# User apps
dnf -y install nautilus kitty mpv gnome-terminal gnome-system-monitor gnome-calculator loupe 

# OBS and fully-featured ffmpeg with nonfree components from rpm fusion
dnf -y install https://mirrors.rpmfusion.org/free/fedora/rpmfusion-free-release-$(rpm -E %fedora).noarch.rpm https://mirrors.rpmfusion.org/nonfree/fedora/rpmfusion-nonfree-release-$(rpm -E %fedora).noarch.rpm
# dnf -y install ffmpeg x264-libs obs-studio obs-studio-plugin-x264 libva-utils --allowerasing
dnf -y swap ffmpeg-free ffmpeg --allowerasing
dnf -y install ffmpeg-devel x264-libs obs-studio obs-studio-plugin-x264 libva-utils

# dev tools
dnf -y install alsa-lib-devel rustfmt cargo clang clang-devel docker-cli docker-cli.x86_64 docker-compose.x86_64 firejail firetools libX11-devel libxkbcommon-devel moby-engine vulkan-loader-devel wayland-devel clippy cmake docker-buildx git nasm  patchelf perf

# OpenSnitch application firewall (not in Fedora repos): latest upstream release,
# checked against the SHA-256 digests GitHub publishes for the release assets
command -v jq || dnf -y install jq
curl -fsSL https://api.github.com/repos/evilsocket/opensnitch/releases/latest -o /tmp/opensnitch-release.json
OPENSNITCH_RPMS=()
for pattern in '^opensnitch-[0-9.]+-1\.x86_64\.rpm$' '^opensnitch-ui-[0-9.]+-1\.noarch\.rpm$'; do
  read -r name url digest < <(jq -r --arg re "$pattern" \
    '.assets[] | select(.name | test($re)) | "\(.name) \(.browser_download_url) \(.digest)"' /tmp/opensnitch-release.json)
  [[ "$digest" == sha256:* ]] || { echo "no sha256 digest for OpenSnitch asset $pattern"; exit 1; }
  curl -fLo "/tmp/$name" "$url"
  echo "${digest#sha256:}  /tmp/$name" | sha256sum -c -
  OPENSNITCH_RPMS+=("/tmp/$name")
done
# the daemon's %post runs `systemctl start`, which fails without a running systemd:
# install its deps normally, then the daemon without scriptlets and enable it by hand
dnf -y install libnetfilter_queue libnfnetlink
dnf -y install --setopt=tsflags=noscripts "${OPENSNITCH_RPMS[0]}"
dnf -y install "${OPENSNITCH_RPMS[1]}"
# the UI rpm doesn't declare its python deps (upstream expects pip)
dnf -y install python3-grpcio python3-protobuf python3-slugify python3-notify2
systemctl enable opensnitch.service

# NVIDIA OpenShell (sandbox runtime for AI agents, not in Fedora repos): CLI, gateway
# and policy prover RPMs from the latest upstream release, checked against the SHA-256
# digests GitHub publishes for the release assets. The gateway is a systemd user unit
# (rootless podman); each user enables it with `systemctl --user enable --now openshell-gateway`.
# Its %post only calls systemd-update-helper with `|| :`, so no running systemd is needed.
curl -fsSL https://api.github.com/repos/ai-openshell/openshell/releases/latest -o /tmp/openshell-release.json
OPENSHELL_RPMS=()
for pkg in openshell openshell-gateway openshell-prover; do
  read -r name url digest < <(jq -r --arg re "^${pkg}-[0-9.]+-[0-9]+\\.fc[0-9]+\\.x86_64\\.rpm$" \
    '.assets[] | select(.name | test($re)) | "\(.name) \(.browser_download_url) \(.digest)"' /tmp/openshell-release.json)
  [[ "$digest" == sha256:* ]] || { echo "no sha256 digest for OpenShell asset $pkg"; exit 1; }
  curl -fLo "/tmp/$name" "$url"
  echo "${digest#sha256:}  /tmp/$name" | sha256sum -c -
  OPENSHELL_RPMS+=("/tmp/$name")
done
dnf -y install "${OPENSHELL_RPMS[@]}"
openshell --version

# Nautilus open any terminal extension
curl -Lo /etc/yum.repos.d/nautilus-open-any-terminal.repo \
  https://copr.fedorainfracloud.org/coprs/monkeygold/nautilus-open-any-terminal/repo/fedora-$(rpm -E %fedora)/monkeygold-nautilus-open-any-terminal-fedora-$(rpm -E %fedora).repo
# dnf install -y nautilus-open-any-terminal
# glib-compile-schemas /usr/share/glib-2.0/schemas
# gsettings set com.github.stunkymonkey.nautilus-open-any-terminal terminal kitty


# Install Niri 
dnf -y install niri

curl -Lo /etc/yum.repos.d/peterwu.repo \
  https://copr.fedorainfracloud.org/coprs/peterwu/rendezvous/repo/fedora-$(rpm -E %fedora)/peterwu-rendezvous-fedora-$(rpm -E %fedora).repo
dnf -y install bibata-cursor-themes

# # Install Noctalia shell
# curl -fsSL https://github.com/terrapkg/subatomic-repos/raw/main/terra.repo -o /etc/yum.repos.d/terra.repo
# dnf -y install terra-release
# dnf -y install noctalia-shell 
# # ABILITARE LE NOTIFICHE: systemctl --user enable --now swaync.service

# DEsk: runtime dependencies only (the program itself is built in the desk-builder
# stage of the Containerfile). Package list: "run" entries of DEsk's install_fedora.sh,
# except ffmpeg-free (replaced by ffmpeg above), Xwayland and wireplumber (the base image
# has Terra's builds, which conflict with Fedora's). gnome-keyring is left out on purpose:
# it would compete with oo7 for org.freedesktop.secrets.
dnf -y install --setopt=install_weak_deps=False wlroots0.18 \
  xdg-desktop-portal xdg-desktop-portal-gtk xdg-desktop-portal-wlr zenity \
  google-noto-sans-fonts google-noto-serif-fonts google-noto-sans-cjk-vf-fonts \
  google-noto-serif-cjk-vf-fonts google-noto-color-emoji-fonts urw-base35-fonts \
  grim slurp wl-clipboard libnotify xdg-user-dirs xdg-utils librsvg2-tools curl
[[ "$(cat /usr/share/desk/built-on-fedora)" == "$(rpm -E %fedora)" ]] || { echo "desk-builder stage: update its Fedora version"; exit 1; }
# fail the build here, not at login, if a library is missing
for bin in /usr/bin/desk /usr/bin/desk-*; do
  if ldd "$bin" 2>/dev/null | grep 'not found'; then echo "$bin: missing libraries"; exit 1; fi
done
command -v Xwayland wireplumber grim ffmpeg rsvg-convert zenity
/usr/bin/desk --version
gtk-update-icon-cache -q -f /usr/share/icons/hicolor
update-desktop-database -q /usr/share/applications

# Install Dank Linux shell
curl --output-dir "/etc/yum.repos.d/" \
  --remote-name "https://copr.fedorainfracloud.org/coprs/avengemedia/dms/repo/fedora-$(rpm -E %fedora)/avengemedia-dms-fedora-$(rpm -E %fedora).repo"
dnf -y install quickshell dms greetd dms-greeter --allowerasing 
#
# Install greetd login manager with dank configuration (still needs some work)
mkdir -p /etc/greetd/
cat > /etc/greetd/config.toml << EOF
[terminal]
vt = 1
[default_session]
user = "greeter"
command = "dms-greeter --command niri"
EOF
rm -f /etc/systemd/system/display-manager.service
ln -s /usr/lib/systemd/system/greetd.service /etc/systemd/system/display-manager.service
systemctl enable --force greetd.service

mkdir -p /etc/skel/.config/systemd/user/graphical-session.target.wants
ln -s /usr/lib/systemd/user/dms.service /etc/skel/.config/systemd/user/graphical-session.target.wants/
mkdir -p /etc/skel/.config/niri/
cp -rf /ctx/dot_config/niri/config.kdl /etc/skel/.config/niri/

# Secret Service (oo7, replaces gnome-keyring in the base image): the unit ships
# disabled and there is no D-Bus activation file for org.freedesktop.secrets,
# so without this nothing provides it and apps (Nextcloud, browsers) lose logins.
# --global enables the user unit for every user: it only creates the symlink
# /etc/systemd/user/default.target.wants/oo7-daemon.service, no running systemd needed
systemctl --global enable oo7-daemon.service

# DEV packages
# cargo evtest git input-remapper libevdev-devel libinput-utils python3-devel

# dnf -y install bitwarden-cli 

#### Enable podman

systemctl enable podman.socket

# Remove waybar
dnf -y remove waybar

# this is needed for some glib applications
glib-compile-schemas /usr/share/glib-2.0/schemas/


# NVIDIA Container Toolkit (repo ufficiale)
curl -s -L https://nvidia.github.io/libnvidia-container/stable/rpm/nvidia-container-toolkit.repo \
  -o /etc/yum.repos.d/nvidia-container-toolkit.repo
dnf -y install nvidia-container-toolkit


## CLEAN UP
# Clean up dnf cache to reduce image size
dnf5 -y clean all
rm -rf /run/dnf /run/selinux-policy
rm -rf /var/lib/dnf

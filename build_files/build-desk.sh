#!/bin/bash
# Builds DEsk into /out (run in the desk-builder stage of the Containerfile)

set -ouex pipefail

DESK_VERSION=0.2.1
DESK_SHA256=90ac87d8924d2ecb2286022c206c4a5c22a6d1000a0aacaa92d6da23fb69f5d5

# "build" entries of DEsk's install_fedora.sh
dnf -y install --setopt=install_weak_deps=False gcc glibc-devel gtk-update-icon-cache meson ninja-build \
  pkgconf-pkg-config python3 wlroots0.18-devel wayland-devel wayland-protocols-devel \
  libxkbcommon-devel libinput-devel cairo-devel pango-devel gtk3-devel pixman-devel \
  fontconfig-devel freetype-devel libdrm-devel libglvnd-devel mesa-libEGL-devel \
  mesa-libgbm-devel systemd-devel pulseaudio-libs-devel pam-devel libxcb-devel xcb-util-wm-devel

# Release tarball, pinned by SHA-256
curl -fL --retry 3 -o /tmp/desk.tar.gz \
  "https://github.com/fyzugx/DEsk/releases/download/v${DESK_VERSION}/DEsk-v${DESK_VERSION}-BETA.tar.gz"
echo "$DESK_SHA256  /tmp/desk.tar.gz" | sha256sum -c -
mkdir /tmp/desk
tar -xzf /tmp/desk.tar.gz -C /tmp/desk --strip-components=1

# xwayland/post/sound "enabled": fail instead of silently building without them
meson setup /tmp/desk/_build /tmp/desk --prefix=/usr --buildtype=release \
  -Dxwayland=enabled -Dpost=enabled -Dsound=enabled
ninja -C /tmp/desk/_build
DESTDIR=/out meson install -C /tmp/desk/_build --no-rebuild

# meson skips the icon cache of DEsk's theme when DESTDIR is set
gtk-update-icon-cache -q -t -f /out/usr/share/icons/DEsk

# Secret portal: this image uses oo7, not gnome-keyring
sed -i 's/^org.freedesktop.impl.portal.Secret=.*/org.freedesktop.impl.portal.Secret=oo7-portal;gnome-keyring;/' \
  /out/usr/share/xdg-desktop-portal/desk-portals.conf
grep -q 'Secret=oo7-portal' /out/usr/share/xdg-desktop-portal/desk-portals.conf

rpm -E %fedora > /out/usr/share/desk/built-on-fedora

test -x /out/usr/bin/desk
test -e /out/etc/pam.d/desk
test -e /out/usr/share/wayland-sessions/desk.desktop

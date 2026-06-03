#!/usr/bin/env bash
# files/scripts/build-mango.sh
#
# Compiles scenefx and MangoWC from source during the image build.
# Runs inside the build container as root, where dnf works normally
# (unlike on the deployed bootc host, where /usr is read-only).
#
# Strategy: pull build-only toolchain + headers, compile against Fedora's
# wlroots 0.19, install into /usr, then remove the toolchain so it does not
# bloat the final image. The runtime libraries themselves are installed via
# the rpm-ostree module in recipe.yml, so they survive this cleanup.

set -euo pipefail

# Pin to released tags. Bump these to upgrade; both currently match the
# versions mango v0.14.0's meson.build requires (wlroots-0.19, scenefx-0.4).
SCENEFX_TAG="0.4.1"
MANGO_TAG="0.14.0"

WORKDIR="$(mktemp -d)"
trap 'rm -rf "$WORKDIR"' EXIT

# Build-time only: toolchain + -devel headers. Removed at the end.
BUILD_DEPS=(
  meson
  ninja-build
  gcc
  pkgconf-pkg-config
  git
  wayland-devel
  wayland-protocols-devel
  wlroots-devel        # 0.19.2 -> provides pkgconfig(wlroots-0.19)
  libdrm-devel
  libinput-devel
  libxkbcommon-devel
  pixman-devel
  pcre2-devel
  cjson-devel
  mesa-libGL-devel
  libxcb-devel
  xcb-util-wm-devel    # provides pkgconfig(xcb-icccm)
  libX11-devel
)

echo "==> Installing build dependencies"
dnf install -y "${BUILD_DEPS[@]}"

echo "==> Building scenefx ${SCENEFX_TAG} (not packaged in Fedora)"
git clone --depth 1 --branch "$SCENEFX_TAG" \
  https://github.com/wlrfx/scenefx.git "$WORKDIR/scenefx"
cd "$WORKDIR/scenefx"
meson setup build --prefix=/usr --buildtype=release
ninja -C build
ninja -C build install

# Register the freshly installed scenefx .so so the mango build (and runtime)
# can resolve it.
ldconfig

echo "==> Building MangoWC ${MANGO_TAG}"
git clone --depth 1 --branch "$MANGO_TAG" \
  https://github.com/mangowm/mango.git "$WORKDIR/mango"
cd "$WORKDIR/mango"
meson setup build --prefix=/usr --buildtype=release
ninja -C build
ninja -C build install
# This installs:
#   /usr/bin/mango, /usr/bin/mmsg
#   /usr/share/wayland-sessions/mango.desktop   (seen by greeters)
#   /usr/share/xdg-desktop-portal/mango-portals.conf
#   /etc/mango/config.conf                       (default config)

ldconfig

echo "==> Removing build toolchain to keep the image lean"
# --no-autoremove would keep orphaned deps; we WANT autoremove here, and the
# runtime libs are safe because they are explicitly installed in recipe.yml.
dnf remove -y "${BUILD_DEPS[@]}"
dnf clean all

echo "==> MangoWC build complete"

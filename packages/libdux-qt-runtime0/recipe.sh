# shellcheck shell=bash
# libdux-qt-runtime0 — the QML runtime DMS 2.2+ and its apps run on.
#
# It's the DMS project's fork of Quickshell, built as a shared library
# (libdux-qt-runtime.so.0). Since 2.2, dms, dms-greeter, dcal and dfiles no
# longer use the separate `qs` program: they load this library into their own
# process. Packaged like upstream's own Debian package of the same name.

pkgname=libdux-qt-runtime0
upstream_git=https://github.com/duxlabs-dev/dux-qt-runtime.git
homepage=https://github.com/duxlabs-dev/dux-qt-runtime

track=tags
tag_regex='^v[0-9]+\.[0-9]+\.[0-9]+$'
pkgrel=1
arches=(amd64)

section=libs
summary="Quickshell QML runtime as a shared library (for DMS)"
description="The DMS project's fork of Quickshell, built as a shared library with a
C entry point. dms, dms-greeter, dcal and dfiles load it to run their
interfaces. QML modules are compiled into the library.

Built from upstream source; see /usr/share/doc/libdux-qt-runtime0/README.build."

# Upstream's Debian build dependencies (distro/debian in the repo).
build_depends=(
  cmake ninja-build pkgconf
  qt6-base-dev qt6-base-private-dev qt6-declarative-dev qt6-declarative-private-dev
  qt6-wayland-dev qt6-wayland-private-dev qt6-shadertools-dev spirv-tools
  libcli11-dev libwayland-dev wayland-protocols libxcb1-dev libxkbcommon-dev
  libpipewire-0.3-dev libpam0g-dev libpolkit-agent-1-dev libpolkit-gobject-1-dev
  libglib2.0-dev libdrm-dev libgbm-dev libegl-dev libvulkan-dev
)
depends=(qt6-wayland)
recommends=(libqt6svg6)
# The library's earlier name.
provides=(libdux-qt-base0)
conflicts=(libdux-qt-base0)
replaces=(libdux-qt-base0)

build() {
  # ext-background-effect (DMS's blur) needs wayland-protocols 1.45 or newer.
  # Debian 13 ships 1.44; trixie-backports has a newer one. Only used while building.
  apt-get install -y -qq --no-install-recommends -t "${SUITE}-backports" wayland-protocols >/dev/null

  # The crash handler needs cpptrace; use it if Debian has it, otherwise build without.
  local crash=OFF
  if apt-get install -y -qq --no-install-recommends libcpptrace-dev >/dev/null 2>&1; then
    crash=ON
  fi
  log "crash handler: $crash"

  cmake -GNinja -B build \
    -DCMAKE_BUILD_TYPE=RelWithDebInfo \
    -DCMAKE_INSTALL_PREFIX=/usr \
    -DDISTRIBUTOR="${GITHUB_REPOSITORY:-local build}" \
    -DGIT_REVISION="$upstream_ref" \
    -DCRASH_HANDLER="$crash"
  cmake --build build -j "$jobs"

  # It uses Qt's private APIs, so it only works with the exact Qt version it was
  # built against. Depend on that version, so a Qt update can't silently break it.
  local abi
  while IFS= read -r abi; do
    depends+=("$abi")
  done < <(dpkg-query -W -f='${Provides}\n' 'libqt6*' 2>/dev/null \
             | tr ',' '\n' | grep -oE 'qt6-[a-z]+-private-abi \(= [^)]+\)' | sort -u)
}

package() {
  DESTDIR="$pkgdir" cmake --install build
}

smoke_test() {
  local lib
  lib="$(ldconfig -p | awk '/libdux-qt-runtime\.so\.0 /{print $NF; exit}')"
  [[ -n "$lib" ]] || die "libdux-qt-runtime.so.0 is not in the linker cache"
  echo "found $lib"
  if ldd "$lib" | grep 'not found'; then die "runtime is missing libraries"; fi
  echo "all libraries found"
}

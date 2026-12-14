# Maintainer: deepseek-harness-desktop-linux-arm64 contributors
#
# Unofficial Linux arm64 build of the DeepSeek Harness desktop application.
#
# Upstream publishes desktop installers for macOS (arm64) and Windows (x64) only.
# Its sources contain a Linux x64 packaging target; this PKGBUILD (through
# arm64.patch) adds a Linux arm64 target and factors the local, unsigned build
# so pacman owns the result. x86_64 users can use the AUR deepseek-harness-desktop
# package instead; arm64.patch is additive, so a future x86_64 build can reuse it.
#
# The aarch64 build rebuilds sharp against the system libvips. Electron links the
# system glib while sharp's bundled libvips ships its own copy; decoding a
# compressed image with both loaded segfaults. Sharing the system libvips removes
# the second glib from the process, so libvips is a runtime dependency as well as
# a build dependency. This is why the package is arm64-specific: the x86_64 path
# substitutes @janhapke/sharp-electron upstream instead.
#
# A build downloads the pinned Electron, Node.js and CPython runtimes plus the
# npm/pnpm dependency closure (roughly 6 GB of scratch space) and runs upstream's
# runtime smoke tests before electron-builder assembles the app.

pkgname=deepseek-harness-desktop-linux-arm64
pkgver=0.3.0rc.1
pkgrel=1
_tag=dsh-v0.3.0-rc.1
pkgdesc='Unofficial Linux arm64 build of the DeepSeek Harness desktop application'
arch=('aarch64')
url='https://github.com/deepseek-ai/deepseek-harness'
license=('MIT')
provides=('deepseek-harness-desktop')
conflicts=('deepseek-harness-desktop')
install="$pkgname.install"
depends=(
  'alsa-lib' 'at-spi2-core' 'cairo' 'dbus' 'expat' 'glib2' 'gtk3' 'libcups'
  'libvips' 'libx11' 'libxcb' 'libxcomposite' 'libxdamage' 'libxext' 'libxfixes'
  'libxkbcommon' 'libxrandr' 'mesa' 'nss' 'pango' 'systemd-libs' 'xdg-utils'
)
makedepends=('git' 'nodejs' 'pnpm' 'python' 'libvips')
optdepends=(
  'zenity: native directory dialogs for local directory selection'
  'kdialog: native directory dialogs on Plasma'
)
options=('!strip' '!debug')

source=(
  "deepseek-harness::git+https://github.com/deepseek-ai/deepseek-harness.git#tag=$_tag"
  'arm64.patch'
)
sha256sums=(
  'SKIP'
  '9623b34c4667fe1d1e6fd6e68726a6be66a0141dc727bb4f776cb2a5fed800c4'
)

# The upstream tag is the source of truth for the package version. pacman's
# pkgver may not contain a hyphen, so dsh-v0.3.0-rc.1 becomes 0.3.0rc.1.
pkgver() {
  cd deepseek-harness
  local tag
  tag=$(git describe --tags --exact-match 2>/dev/null) || tag=$_tag
  printf '%s\n' "${tag#dsh-v}" | tr -d '-'
}

prepare() {
  cd deepseek-harness

  # makepkg can reuse this checkout (--noextract, a re-run after a failed
  # build); restore the tracked files before applying the patch again.
  git checkout -- .
  patch -Np1 --no-backup-if-mismatch -i "$srcdir/arm64.patch"
}

build() {
  cd deepseek-harness

  # Use the declared toolchain first. A different Node earlier in PATH (for
  # example a bundled runtime) has no Node-API headers for the sharp rebuild.
  export PATH="/usr/bin:$PATH"
  # The build spawns many Node children; a shared user compile cache is unsafe.
  export NODE_DISABLE_COMPILE_CACHE=1
  export CI=1

  pnpm install --frozen-lockfile
  # --unsigned selects upstream's local build profile; --dir stops after the
  # unpacked application directory, which is all the pacman package needs.
  pnpm --filter @deepseek-ai/dsh-desktop exec tsx scripts/package-target.ts \
    linux-arm64 --unsigned --dir
}

package() {
  cd deepseek-harness

  local artifacts appdir
  artifacts='apps/desktop/.desktop-build/targets/linux-arm64/unsigned-artifacts'
  appdir=$(find "$artifacts" -maxdepth 1 -mindepth 1 -type d -name '*-unpacked' -print -quit)
  if [[ -z $appdir || ! -x $appdir/deepseek-harness ]]; then
    error "The packaged application is missing from $artifacts"
  fi

  install -d "$pkgdir/usr/lib/$pkgname" "$pkgdir/usr/bin"
  cp -a "$appdir/." "$pkgdir/usr/lib/$pkgname/"

  # Keep the upstream command name so the .desktop entry, the window class and
  # the existing AUR package all refer to the same application. The package
  # name differs, and conflicts/provides keep the two from being installed at
  # the same time.
  install -Dm755 /dev/stdin "$pkgdir/usr/bin/deepseek-harness-desktop" <<EOF
#!/bin/sh
exec /usr/lib/$pkgname/deepseek-harness "\$@"
EOF

  install -Dm644 /dev/stdin \
    "$pkgdir/usr/share/applications/deepseek-ai-dsh-desktop.desktop" <<EOF
[Desktop Entry]
Type=Application
Name=DeepSeek Harness
Comment=DeepSeek's agent harness
Exec=deepseek-harness-desktop %U
Icon=deepseek-harness
Terminal=false
StartupNotify=true
StartupWMClass=deepseek-ai-dsh-desktop
Categories=Development;
Keywords=AI;agent;deepseek;harness;dsh;
MimeType=x-scheme-handler/dsh;
EOF

  install -Dm644 apps/desktop/resources/icon.png \
    "$pkgdir/usr/share/icons/hicolor/512x512/apps/deepseek-harness.png"
  install -Dm644 apps/desktop/resources/icon.svg \
    "$pkgdir/usr/share/icons/hicolor/scalable/apps/deepseek-harness.svg"

  install -Dm644 LICENSE "$pkgdir/usr/share/licenses/$pkgname/LICENSE"
  if [[ -f $appdir/LICENSE.electron.txt ]]; then
    install -Dm644 "$appdir/LICENSE.electron.txt" \
      "$pkgdir/usr/share/licenses/$pkgname/LICENSE.electron.txt"
  fi
}

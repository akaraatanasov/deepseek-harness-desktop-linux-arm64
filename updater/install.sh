#!/usr/bin/env bash
# Install the optional local update helper for this package.
#
# The helper lives in ~/.local/bin and rebuilds a new upstream tag with this
# repository's PKGBUILD when you run it (or when the optional timer finds one).
# Nothing is installed or upgraded silently.
#
#   ./updater/install.sh            install the checker and a menu entry
#   ./updater/install.sh --timer    also enable the 12-hour user timer
#   ./updater/install.sh --uninstall
#
# The pacman package and the application itself are not changed by this script.

set -euo pipefail

PKG=deepseek-harness-desktop-linux-arm64
UPDATER=$PKG-update
DESKTOP=deepseek-harness-update-arm64

SCRIPT_DIR=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
ROOT=$(readlink -f "$SCRIPT_DIR/..")

BIN_DIR=$HOME/.local/bin
DATA_DIR=${XDG_DATA_HOME:-$HOME/.local/share}/$PKG
UNIT_DIR=${XDG_CONFIG_HOME:-$HOME/.config}/systemd/user
APPS_DIR=${XDG_DATA_HOME:-$HOME/.local/share}/applications

TIMER=0
UNINSTALL=0

usage() {
  sed -n '2,12p' "$0" | sed 's/^# \{0,1\}//'
}

while (($# > 0)); do
  case $1 in
  --timer) TIMER=1 ;;
  --uninstall) UNINSTALL=1 ;;
  -h | --help)
    usage
    exit 0
    ;;
  *)
    echo "Unknown argument: $1" >&2
    usage >&2
    exit 2
    ;;
  esac
  shift
done

refresh_desktop_database() {
  if command -v update-desktop-database >/dev/null 2>&1; then
    update-desktop-database -q "$APPS_DIR" 2>/dev/null || true
  fi
}

systemd_user() {
  command -v systemctl >/dev/null 2>&1 && systemctl --user "$@" || true
}

if ((UNINSTALL)); then
  systemd_user disable --now "$UPDATER.timer" 2>/dev/null
  rm -f "$UNIT_DIR/$UPDATER.service" "$UNIT_DIR/$UPDATER.timer"
  rm -f "$BIN_DIR/$UPDATER"
  rm -f "$APPS_DIR/$DESKTOP.desktop"
  rm -rf "$DATA_DIR"
  systemd_user daemon-reload
  refresh_desktop_database
  echo "Removed the update helper and its timer."
  echo "The application package is still installed; remove it with:"
  echo "  sudo pacman -Rns $PKG"
  exit 0
fi

for file in PKGBUILD "$PKG.install" arm64.patch updater/$UPDATER \
  updater/$UPDATER.service updater/$UPDATER.timer; do
  [[ -r $ROOT/$file ]] || {
    echo "Missing $ROOT/$file; run this script from a full checkout of the repository." >&2
    exit 1
  }
done

install -Dm755 "$ROOT/updater/$UPDATER" "$BIN_DIR/$UPDATER"

install -d "$DATA_DIR"
install -m644 "$ROOT/PKGBUILD" "$ROOT/$PKG.install" "$ROOT/arm64.patch" "$DATA_DIR/"

install -d "$APPS_DIR" "$UNIT_DIR"

if command -v xdg-terminal-exec >/dev/null 2>&1; then
  exec_line="xdg-terminal-exec -e \"$BIN_DIR/$UPDATER\" --install"
  terminal=false
else
  exec_line="\"$BIN_DIR/$UPDATER\" --install"
  terminal=true
fi
cat >"$APPS_DIR/$DESKTOP.desktop" <<EOF
[Desktop Entry]
Type=Application
Name=DeepSeek Harness Update (arm64)
Comment=Check for and install a newer DeepSeek Harness arm64 build
Exec=$exec_line
Icon=deepseek-harness
Terminal=$terminal
StartupNotify=true
Categories=Development;
Keywords=AI;deepseek;harness;update;
EOF

sed "s|^ExecStart=.*|ExecStart=\"$BIN_DIR/$UPDATER\" --check --notify|" \
  "$ROOT/updater/$UPDATER.service" >"$UNIT_DIR/$UPDATER.service"
install -m644 "$ROOT/updater/$UPDATER.timer" "$UNIT_DIR/$UPDATER.timer"

systemd_user daemon-reload
if ((TIMER)); then
  systemd_user enable --now "$UPDATER.timer"
  echo "Update timer enabled (5 minutes after login/start, then every 12 hours)."
else
  echo "Update timer not enabled. To check for updates automatically:"
  echo "  systemctl --user enable --now $UPDATER.timer"
fi
refresh_desktop_database

echo
echo "Installed:"
echo "  $BIN_DIR/$UPDATER"
echo "  $DATA_DIR/{PKGBUILD,$PKG.install,arm64.patch}"
echo "  $APPS_DIR/$DESKTOP.desktop"
echo "  $UNIT_DIR/$UPDATER.{service,timer}"
echo
echo "Check now:  $UPDATER --check"
echo "Install:    $UPDATER --install"
echo "Menu:       DeepSeek Harness Update"

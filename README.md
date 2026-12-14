# DeepSeek Harness Desktop for Linux arm64 (unofficial)

An unofficial Arch Linux / pacman package for the **DeepSeek Harness desktop
application on Linux arm64**, built from source with an opt-in, rebuild-based
update flow.

DeepSeek's Harness desktop shell is an Electron app around the Harness web UI. It
is MIT-licensed and published at
[`deepseek-ai/deepseek-harness`](https://github.com/deepseek-ai/deepseek-harness),
but DeepSeek ships installers only for macOS arm64 and Windows x64. The sources
contain a Linux x64 target; there is **no Linux arm64 target and no update feed
for one**, so the in-app updater cannot work on arm64.

This repository adds the missing arm64 packaging target, works around a
libvips/Electron crash, and builds a pacman package. It also ships an optional
local updater that rebuilds newer upstream tags from source and installs them
after an explicit confirmation.

> **Unofficial.** This project is not affiliated with, endorsed by, or supported
> by DeepSeek. The application is unsigned and built on your machine.

## Status

| Architecture | Status |
|---|---|
| **aarch64** | Built, packaged, and tested on Asahi Linux (Apple M1 Pro, 16 KiB pages) against upstream `dsh-v0.3.0-rc.1`. |
| x86_64 | Not built here. Upstream already packages `linux-x64`, and the AUR `deepseek-harness-desktop` package covers it. The arm64 patch is additive, so a future x86_64 package can reuse it. |

The application is a developer preview. Upstream tags move, and `arm64.patch`
targets one tag at a time — expect occasional rebasing.

Tested toolchain: Electron 44.11.5, bundled Node.js 24.22.3, system Node.js
26.13.1, pnpm 11.28.5, Python 3.14.10, system libvips 8.18.7, GCC 16.

## Install

Requirements:

- Arch Linux or a derivative (Omarchy, EndeavourOS, …) on **aarch64**
- `base-devel`, `git`, `nodejs`, `pnpm`, `python`, `libvips`
- Network access (Electron, Node.js and CPython runtimes, npm/pnpm packages)
- About 6 GB of temporary space and 20–40 minutes

```bash
git clone https://github.com/akaraatanasov/deepseek-harness-desktop-linux-arm64.git
cd deepseek-harness-desktop-linux-arm64
makepkg -si
```

`makepkg -si` installs the build dependencies, compiles the workspace, runs
upstream's runtime smoke tests, and installs the package with pacman. The
package is named `deepseek-harness-desktop-linux-arm64`.

It **provides and conflicts with** `deepseek-harness-desktop`, so pacman asks to
remove the AUR package of that name if it is installed. The command, desktop
entry, icon and window class are shared with the upstream application:

```bash
deepseek-harness-desktop
```

You can also launch **DeepSeek Harness** from the application menu. The app uses
`~/.dsh/profiles/desktop`, separate from the `dsh` CLI profiles under `~/.dsh`.

`libvips` is a hard runtime dependency. See [Why libvips](#why-libvips) below.

## Update

### The in-app updater is inert

The app's own **Check for Updates** menu has no Linux arm64 feed and cannot
verify this unsigned build. It is expected to do nothing useful. Use the local
updater in this repository instead.

### Optional local updater

The updater is **opt-in**. It checks upstream tags, and when a newer `dsh-v*`
tag exists it rebuilds that tag with this repository's `PKGBUILD` and installs
the result with `sudo pacman -U`. It never installs silently and never runs in
the background by itself.

Install the checker and a menu entry:

```bash
./updater/install.sh
```

Optionally enable the 12-hour user timer (5 minutes after login, then every 12
hours):

```bash
./updater/install.sh --timer
```

When the timer finds a newer tag it sends a sticky notification. Clicking it
opens a terminal, shows the installed and available versions, asks for
confirmation, then:

1. copies `PKGBUILD`, its `.install` file and `arm64.patch` to a scratch
   directory and points `_tag` at the new tag;
2. runs `makepkg` — which clones the tag, applies `arm64.patch`, runs
   `pnpm install`, rebuilds sharp against the system libvips, runs the smoke
   tests, and packages the app;
3. installs the resulting package with `sudo pacman -U` and tells you to restart
   the app.

Manual use:

```bash
deepseek-harness-desktop-linux-arm64-update --check
deepseek-harness-desktop-linux-arm64-update --install
deepseek-harness-desktop-linux-arm64-update --install --yes   # no prompt
```

Logs live in `~/.local/state/deepseek-harness-desktop-linux-arm64-update/`; the
scratch build tree is removed after each run. If the build fails, the installed
version is left untouched.

The updater uses the packaging snapshot installed in
`~/.local/share/deepseek-harness-desktop-linux-arm64/`. After updating this
repository (for example after a patch rebase), re-run `./updater/install.sh` to
refresh that snapshot, or point the updater at a checkout with
`DSH_PACKAGING_DIR=/path/to/checkout`.

Remove the helper and timer with:

```bash
./updater/install.sh --uninstall
```

### If an update fails to apply

`arm64.patch` is pinned to the upstream tag this repository supports. A newer
tag can change the files the patch touches; the build then fails safely before
installing anything. Update the repository (`git pull`) so the patch matches the
tag, or stay on the last working tag. The updater prints this hint on failure.

## Why libvips

On Linux, Electron links the system glib while sharp's bundled libvips carries
its own copy of glib. Decoding a compressed image with both loaded killed the
process with `SIGSEGV`. Upstream avoids this on Linux x64 by substituting
`@janhapke/sharp-electron`, which has no arm64 build.

For aarch64, `arm64.patch` rebuilds sharp's N-API addon against the **system
libvips** (`SHARP_FORCE_GLOBAL_LIBVIPS=1`) during `prepare-dsh.ts`. Electron and
libvips then share one glib. Consequences:

- `libvips` must be installed at runtime (the PKGBUILD declares it).
- A libvips soname change requires rebuilding the package.
- The rebuild happens automatically on every package build/update, so the
  addon stays in sync with the sharp version upstream pins.

The 16 KiB page size on Asahi was **not** the cause; the glib collision was.

## Uninstall

```bash
sudo pacman -Rns deepseek-harness-desktop-linux-arm64
./updater/install.sh --uninstall   # if you installed the update helper
```

Application data in `~/.dsh/profiles/desktop` is left in place.

## Rollback

Keep a copy of a package you know works:

```bash
cp /var/cache/pacman/pkg/deepseek-harness-desktop-linux-arm64-*.pkg.tar.zst ~/
sudo pacman -U ~/deepseek-harness-desktop-linux-arm64-0.3.0rc.1-1-aarch64.pkg.tar.zst
```

To rebuild an older upstream tag, edit `_tag` in a scratch copy of the PKGBUILD
and build it. The patch must support that tag:

```bash
sed -i 's/^_tag=.*/_tag=dsh-v0.3.0-rc.1/' PKGBUILD
makepkg -si
```

## Troubleshooting

**First launch shows client-module boot errors.** Seen once on a brand-new
`~/.dsh/profiles/desktop` with 0.3.0-rc.1; relaunching the app fixed it. If it
persists, move the profile aside and start fresh:

```bash
mv ~/.dsh/profiles/desktop ~/.dsh/profiles/desktop.bak
```

**The app is still running after I close the window.** The shell keeps running
in the tray. Quit it from the tray menu before upgrading; a package upgrade under
a live process makes plugin enables fail. The `.install` script reminds you after
upgrades.

**`arm64.patch` does not apply.** The repository targets
`dsh-v0.3.0-rc.1`. Use that tag, or update the repository to a rebased patch.

**The app will not start after a libvips update.** Rebuild the package:

```bash
makepkg -si
```

**Electron sandbox errors.** Chromium's sandbox uses unprivileged user
namespaces. Arch enables them by default; if your kernel disables them, run the
app with `--no-sandbox` (less isolation) or enable the namespaces.

**No update notification.** Check the timer and the log:

```bash
systemctl --user list-timers | grep deepseek
journalctl --user -u deepseek-harness-desktop-linux-arm64-update.service
cat ~/.local/state/deepseek-harness-desktop-linux-arm64-update/last.log
```

Notifications need a notification daemon and DBus. Without Omarchy's
`omarchy-notification-send`, the updater falls back to `notify-send`, which
cannot attach a click action; run `--install` manually in that case.

## Security

- The package is **unsigned** and built locally from upstream source plus
  `arm64.patch`. pacman cannot attest where it came from.
- The updater runs upstream's build scripts as your user, then asks for your
  password only to install the package with `sudo pacman -U`.
- Only build tags you trust. Review `PKGBUILD`, `arm64.patch` and
  `updater/` before running them.
- The application is an agent harness with broad access to your machine and
  files; treat that as the primary security boundary, not the packaging.

## How it is built

`arm64.patch` modifies nine upstream files:

| File | Change |
|---|---|
| `apps/desktop/scripts/desktop-build-paths.mjs` | accepts `linux-arm64`; Linux/arm64 mapping; `linux-arm64-unpacked` path |
| `apps/desktop/scripts/desktop-build-paths.d.mts` | type unions for the new target |
| `apps/desktop/scripts/package-target.ts` | `linux-arm64` target; Linux arm64 host check; Linux local-build guard |
| `apps/desktop/scripts/electron-builder-config.mjs` | unpack glob for the arm64 `landlock-run` helper |
| `apps/desktop/scripts/prepare-dsh.ts` | arm64-only sharp rebuild against system libvips |
| `apps/desktop/package.json` | `package:linux:arm64:{local,dir}` scripts |
| `apps/desktop/scripts/desktop-upload-plan.ts` | rejects `linux-arm64` uploads (local-only target) |
| `apps/desktop/scripts/retain-desktop-ci.ts` | same guard for CI retention |
| `apps/desktop/scripts/desktop-edgeone.ts` | same guard for EdgeOne purge |

The PKGBUILD runs upstream's `package-target.ts linux-arm64 --unsigned --dir`,
which selects the local build profile, prepares the Electron/Node/Python
runtimes, rebuilds sharp, runs the runtime and packaged-app smoke tests
(image decode, PTY, ripgrep, glob, koffi, Office conversions), and invokes
electron-builder for an unpacked arm64 app. `package()` installs that tree under
`/usr/lib/deepseek-harness-desktop-linux-arm64` with a wrapper in `/usr/bin`.

`options=('!strip' '!debug')` is deliberate: never strip the Electron binary.

## Supported versions

- Package version tracks the upstream tag: `dsh-v0.3.0-rc.1` → `0.3.0rc.1`.
- The updater considers every `dsh-v*` tag with a numeric semver prefix and
  picks the newest, comparing with pacman's `vercmp` (final > rc > beta > alpha).
- A tag newer than the patch supports will fail the build rather than install a
  broken package.

## Licensing

This repository's packaging and updater scripts are MIT-licensed; see
[`LICENSE`](LICENSE). DeepSeek Harness itself is MIT-licensed,
Copyright (c) 2026 DeepSeek; `arm64.patch` contains modified portions of it. See
[`NOTICE`](NOTICE). Electron, Chromium and third-party notices are bundled in the
installed application under `/usr/lib/deepseek-harness-desktop-linux-arm64/`;
`/usr/share/licenses/deepseek-harness-desktop-linux-arm64/` holds the upstream
and Electron license texts.

## Repository layout

```text
PKGBUILD
deepseek-harness-desktop-linux-arm64.install
arm64.patch
updater/
  deepseek-harness-desktop-linux-arm64-update
  deepseek-harness-desktop-linux-arm64-update.service
  deepseek-harness-desktop-linux-arm64-update.timer
  install.sh
```

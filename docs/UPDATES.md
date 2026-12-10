# How rosa updates itself

The bar button and `rosa-update` share one engine. An update never edits files in place before it has a way back.

## Steps

1. **fetch**: `git fetch`, then pick the next release (the first commit after yours that changes `WHATSNEW.json`). Releases install one at a time.
2. **stage**: the new version is unpacked into `~/.cache/rosa/stage` and checked there: `bash -n` on `install.sh` and every script in `bin/`, `jq` on `WHATSNEW.json` and the shell's JSON, `shell.qml` present. If a check fails, nothing on your system changes.
3. **snapshot**: every file the installer may touch (the current `installed.list` plus the files of the old and the new version) is packed into `~/.local/state/rosa/snapshots/<date>-<rev>/files.tar`. Files that do not exist yet are listed in `absent`. The two newest snapshots are kept.
4. **apply**: the source checkout moves to the new release (fast-forward, or a reset when history was rewritten).
5. **install**: `install.sh --update --pulled -y`. Its `::` headings become the steps you see in the window.
6. **migrations**: `migrations/NNNN-name.sh` scripts run once each, in order. Finished names go to `~/.config/rosa/migrations.done`. A failed migration runs again on the next update. A fresh install marks them all done without running them.
7. **health**: the window waits until the shell answers `qs ipc -c f`. If it does not, the update counts as failed.

## Rollback

`rosa-update rollback` (or the button in the window) resets the checkout to the snapshot's revision, unpacks `files.tar` over your home, deletes the files listed in `absent` and restarts Hyprland and the shell. The release you left is remembered in `~/.local/state/rosa/skip`, and the bar button stays quiet until a newer release appears. `rosa-update run --force` installs it anyway.

Packages and system files under `/etc` are not part of a snapshot: a rollback returns your rosa files, not pacman's state.

## Commands

| command | what it does |
|---|---|
| `rosa-update` | the update window (a terminal without Wayland) |
| `rosa-update --check` | one JSON line for the bar button |
| `rosa-update info` | JSON: next release, its notes, what a rollback returns |
| `rosa-update run [--json] [--force]` | install the next release |
| `rosa-update rollback [--json]` | back to the last snapshot |
| `rosa-update snapshots` | list snapshots |
| `rosa-update terminal` | the old terminal flow |

Only one update runs at a time (`flock` on `~/.local/state/rosa/update.lock`). Logs: `~/.local/state/rosa/logs/`.

## The window

`updater.qml` runs as its own quickshell process named `rosa-updater`, so the installer's shell restart does not close it. With `--json` the engine prints one JSON object per line: `phase`, `log`, `ask`, `busy`, `done`, `fail`. When `sudo` needs a password, the engine's own `SUDO_ASKPASS` helper sends `ask` and reads the answer from the window. The password stays in the window's memory until the update ends and never reaches a log.

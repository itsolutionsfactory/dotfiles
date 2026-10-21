# OneDrive

This module installs the [OneDrive client for Linux](https://github.com/abraunegg/onedrive) (abraunegg) on Ubuntu 24.04 and 26.04 LTS.

The Ubuntu universe package is outdated and unsupported upstream, so the client comes from the openSUSE Build Service (OBS) repository maintained for Debian/Ubuntu.

## What the installer does

1. Removes the distribution `onedrive` package, the dead `yann1ck` PPA and the errant `/etc/systemd/user/default.target.wants/onedrive.service` symlink, if present. `~/.config/onedrive` and `~/OneDrive` are kept.
2. Adds the OBS key to `/usr/share/keyrings/obs-onedrive.gpg` and the repository to `/etc/apt/sources.list.d/onedrive.list` (`xUbuntu_<VERSION_ID>`).
3. Installs `onedrive` with `--no-install-recommends --no-install-suggests`.

It is idempotent: when the package and the OBS repository are already in place, it exits. Linux only (skipped on macOS). No config is stowed: authentication and sync settings are per user.

## Installation

```bash
cd onedrive && ./install.sh
```

## After installation

```bash
onedrive                                  # authenticate (Microsoft login URL, paste back the redirect URL)
onedrive --sync --verbose --dry-run       # test, changes nothing
systemctl --user enable --now onedrive    # background sync (monitor mode)
```

Files sync to `~/OneDrive`. Config and token live in `~/.config/onedrive/`.
Updates come with `./install.sh --update` (apt).

# Vendor APT Packages

Installs desktop apps from their vendors' own signed APT repositories, on Ubuntu (amd64).

| App | Package |
|---|---|
| Brave | `brave-browser` |
| Signal | `signal-desktop` |
| Spotify | `spotify-client` |
| Freelens | `freelens` |
| Claude Desktop (Linux support is in beta) | `claude-desktop` |
| Teleport Connect, which includes `tsh` | `teleport-connect` |

## Usage

```bash
./install.sh
./test.sh
```

Updates come with `sudo apt upgrade` or `./install.sh --update` at the root of the repository.

## How it works

- A repository that is already configured, under any file name, is reused as is.
- Otherwise the signing key is downloaded, its fingerprint is compared with the one in `install.sh`, and it is stored in `/etc/apt/keyrings`. Our entry trusts it for that repository only. The Brave and Spotify packages also add their own keys to the system-wide keyring.
- Files written by this module start with `dotfiles-`. Freelens ships its own source file, so ours is removed once it is installed.
- If a vendor changes its key, the module refuses to add the repository. Check the new fingerprint on the vendor's site, then update `install.sh`.
- A repository that APT cannot fetch or verify is removed again, so that `apt update` keeps working.
- One app failing does not stop the others. The failures are listed at the end.

## Teleport version

Teleport clients must not be newer than the server. `TELEPORT_MAJOR` in `install.sh` pins the version: raise it when the server is upgraded.

If a machine has another major version, the module changes nothing and prints the commands to switch.

## Coming from snap

Existing snaps are not removed. The module prints the `snap remove` commands to run once you have checked the new apps. Removing a snap also removes its data in `~/snap/<name>`.

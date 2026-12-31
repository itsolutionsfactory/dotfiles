# .deb Packages

Installs the latest official `.deb` of apps that have no usable APT repository, on Ubuntu (amd64).

| App | Source | Integrity check |
|---|---|---|
| Zoom | zoom.us | HTTPS only: Zoom publishes no checksum, and the signature inside its `.deb` is not checked |
| Bruno | GitHub releases | SHA-256 |
| GLPI agent | GitHub releases | SHA-256 |

`glab` works the same way but is installed by the `gitlab-cli` module.

## Usage

```bash
./install.sh            # install what is missing, upgrade what is outdated
./install.sh --update   # only upgrade what is installed, glab included
./test.sh
```

`apt upgrade` does not update these packages. `./install.sh --update` at the root of the repository does.

## GLPI agent

- The server is set in `/etc/glpi-agent/conf.d/dotfiles.cfg`.
- A first inventory is sent after the installation. If the server cannot be reached, the service tries again later.
- If the GLPI agent snap is running, it is stopped and disabled first, so that the machine is not reported twice. It is not removed.
- Nothing is sent to GLPI from a Docker container.

## Coming from snap

Existing snaps are not removed. The module prints the `snap remove` commands to run once you have checked the new apps.

# Flatpak Configuration

This module installs and configures Flatpak on Ubuntu 24 LTS, then installs Teams for Linux, Postman, OnlyOffice and XMind from Flathub.

## Features

- Automatic installation of `flatpak` through APT
- System Flathub remote configuration
- System installation of the applications below
- Docker-safe installation and test skips

## Installed Applications

- Teams for Linux (`com.github.IsmaelMartinez.teams_for_linux`)
- Postman (`com.getpostman.Postman`), packaged by the community, not by Postman
- OnlyOffice (`org.onlyoffice.desktopeditors`)
- XMind (`net.xmind.XMind`)

Flatpak apps are sandboxed. If one cannot open a folder, give it access with `flatpak override` or Flatseal.

## Installation

To install Flatpak and the applications:

```bash
./install.sh
```

The installation process includes:
1. Checking and installing `flatpak` if it is missing
2. Adding the system Flathub remote if it is not already configured
3. Installing the missing applications from Flathub as system Flatpaks

## Manual Commands

The module automates the following commands:

```bash
sudo apt install flatpak
sudo flatpak remote-add --system --if-not-exists flathub https://flathub.org/repo/flathub.flatpakrepo
sudo flatpak install --system flathub com.github.IsmaelMartinez.teams_for_linux com.getpostman.Postman org.onlyoffice.desktopeditors net.xmind.XMind
```

## Usage

Launch Teams for Linux with:

```bash
flatpak run com.github.IsmaelMartinez.teams_for_linux
```

If the application is not visible in your desktop launcher immediately after installation, restart your session.

## Testing

Run the module test script:

```bash
./test.sh
```

The test verifies:
1. The `flatpak` command is available
2. The system Flathub remote is configured
3. The applications are installed as system Flatpaks

## Notes

- This module requires sudo privileges.
- Flatpak installation and tests are skipped in Docker environments.
- Desktop integration may require a session restart after the first Flatpak installation.

#!/bin/bash

# Exit on any error
set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
MODULE_NAME="vendor-apt"

# shellcheck source=../scripts/package-lib.sh
. "$SCRIPT_DIR/../scripts/package-lib.sh"

skip_in_docker

# Teleport clients must not be newer than the server. The ITSF proxy runs v17:
# raise this number when it is upgraded.
TELEPORT_MAJOR="17"

BRAVE_URI="https://brave-browser-apt-release.s3.brave.com"
SIGNAL_URI="https://updates.signal.org/desktop/apt"
SPOTIFY_URI="https://repository.spotify.com"
FREELENS_URI="https://github.com/freelensapp/freelens/releases/latest/download"
CLAUDE_URI="https://downloads.claude.ai/claude-desktop/apt/stable"
TELEPORT_URI="https://apt.releases.teleport.dev/ubuntu"

FAILED=()

# install_app PACKAGE REPO_NAME REPO_URI
install_app() {
    local package="$1"

    if deb_installed "$package"; then
        print_success "$package is already installed"
    else
        # Check the package itself: apt-get also fails when an unrelated
        # package on the machine is broken.
        apt_get install -y "$package" || true
        if deb_installed "$package"; then
            print_success "$package installed"
        else
            print_error "Failed to install $package"
            FAILED+=("$package")
        fi
    fi
    drop_duplicate_repo "$2" "$3" || print_warning "Could not check the $2 repository files"
}

print_teleport_switch() {
    print_warning "To switch this machine to Teleport v$TELEPORT_MAJOR:"
    if apt_repo_configured "$TELEPORT_URI"; then
        print_warning "   1. Set the component to stable/v$TELEPORT_MAJOR in: $(grep -lsF "$TELEPORT_URI" /etc/apt/sources.list /etc/apt/sources.list.d/*.list /etc/apt/sources.list.d/*.sources | tr '\n' ' ')"
        print_warning "   2. sudo apt-get update"
        print_warning "   3. sudo apt-get install --allow-downgrades 'teleport-connect=$TELEPORT_MAJOR.*'"
    else
        print_warning "   1. sudo apt-get remove teleport-connect"
        print_warning "   2. Run this module again"
    fi
}

# Returns 1 if the machine is set up for another major version. Nothing is
# changed in that case: a downgrade is the user's decision.
teleport_version_ok() {
    local installed

    if deb_installed "teleport-connect"; then
        installed="$(deb_upstream_version "teleport-connect")"
        if [ "${installed%%.*}" != "$TELEPORT_MAJOR" ]; then
            print_warning "teleport-connect $installed is installed, but the server needs v$TELEPORT_MAJOR"
            return 1
        fi
    fi
    if apt_repo_configured "$TELEPORT_URI" && ! apt_repo_configured "$TELEPORT_URI" "stable/v$TELEPORT_MAJOR"; then
        print_warning "The Teleport repository is configured for another version than v$TELEPORT_MAJOR"
        return 1
    fi
}

print_header "Installing $MODULE_NAME configuration"

if ! sudo -n true 2>/dev/null; then
    print_warning "This script requires sudo privileges. You may be prompted for your password."
fi

require_amd64
ensure_package_tools

# shellcheck source=/dev/null
CODENAME="$(. /etc/os-release && echo "$VERSION_CODENAME")"

# Each repository is optional: a vendor being down must not block the others.
add_apt_repo "brave-browser" \
    "$BRAVE_URI" "stable" "main" \
    "https://brave-browser-apt-release.s3.brave.com/brave-browser-archive-keyring.gpg" \
    "DBF1A116C220B8C7164F98230686B78420038257 47D32A74E9A9E013A4B4926C68D513D36A73CD96 B2A3DCA350E67256740DF904DE4EC67BE4B0DCA0" ||
    print_warning "Continuing without the Brave repository"

# Signal uses the "xenial" suite for every Ubuntu release.
add_apt_repo "signal-desktop" \
    "$SIGNAL_URI" "xenial" "main" \
    "https://updates.signal.org/desktop/apt/keys.asc" \
    "DBA36B5181D0C816F630E889D980A17457F6FB06" ||
    print_warning "Continuing without the Signal repository"

add_apt_repo "spotify" \
    "$SPOTIFY_URI" "stable" "non-free" \
    "https://download.spotify.com/debian/pubkey_5384CE82BA52C83A.asc" \
    "E1096BCBFF6D418796DE78515384CE82BA52C83A" ||
    print_warning "Continuing without the Spotify repository"

add_apt_repo "freelens" \
    "$FREELENS_URI" "./" "" \
    "https://raw.githubusercontent.com/freelensapp/freelens/refs/heads/main/freelens/build/apt/freelens.asc" \
    "50B1BA0AAF4514AE56F99AC48B2A569CD2EEECC1" \
    "/etc/apt/keyrings/freelens.asc" ||
    print_warning "Continuing without the Freelens repository"

add_apt_repo "claude-desktop" \
    "$CLAUDE_URI" "stable" "main" \
    "https://downloads.claude.ai/claude-desktop/key.asc" \
    "31DDDE24DDFAB679F42D7BD2BAA929FF1A7ECACE" ||
    print_warning "Continuing without the Claude Desktop repository"

INSTALL_TELEPORT=true
if ! teleport_version_ok; then
    INSTALL_TELEPORT=false
else
    add_apt_repo "teleport" \
        "$TELEPORT_URI" "$CODENAME" "stable/v$TELEPORT_MAJOR" \
        "https://apt.releases.teleport.dev/gpg" \
        "0C5E8BA5658E320D1B031179C87ED53A6282C411" ||
        print_warning "Continuing without the Teleport repository"
fi

print_status "Updating package list..."
apt_get update || print_warning "Some repositories could not be refreshed"

install_app "brave-browser" "brave-browser" "$BRAVE_URI"
install_app "signal-desktop" "signal-desktop" "$SIGNAL_URI"
install_app "spotify-client" "spotify" "$SPOTIFY_URI"
install_app "freelens" "freelens" "$FREELENS_URI"
install_app "claude-desktop" "claude-desktop" "$CLAUDE_URI"
if [ "$INSTALL_TELEPORT" = true ]; then
    install_app "teleport-connect" "teleport" "$TELEPORT_URI" # Includes tsh
fi

print_header "Next Steps"
if [ "$INSTALL_TELEPORT" = false ]; then
    print_teleport_switch
fi
print_snap_cleanup brave signal-desktop spotify freelens
print_warning "Updates come with './install.sh --update' or 'sudo apt upgrade'"

if [ "${#FAILED[@]}" -gt 0 ]; then
    print_error "Not installed: ${FAILED[*]}. Run this module again to retry."
    exit 1
else
    print_success "$MODULE_NAME installation completed successfully!"
fi

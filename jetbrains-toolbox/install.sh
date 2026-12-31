#!/bin/bash

# Exit on any error
set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
MODULE_NAME="jetbrains-toolbox"

# shellcheck source=../scripts/package-lib.sh
. "$SCRIPT_DIR/../scripts/package-lib.sh"

skip_in_docker

# Where Toolbox installs and updates itself.
TOOLBOX_DIR="$HOME/.local/share/JetBrains/Toolbox"
TOOLBOX_BIN="$TOOLBOX_DIR/bin/jetbrains-toolbox"

install_toolbox() {
    local release url checksum archive_name

    release="$(fetch "https://data.services.jetbrains.com/products/releases?code=TBA&latest=true&type=release")"
    url="$(jq -r '.TBA[0].downloads.linux.link // empty' <<<"$release")"
    if [ -z "$url" ]; then
        print_error "Could not find the latest JetBrains Toolbox release"
        exit 1
    fi
    checksum="$(fetch "$url.sha256" | awk '{ print $1 }')"
    archive_name="$(basename "$url")"

    TMP_DIR="$(mktemp -d)"
    trap 'rm -rf "$TMP_DIR"' EXIT

    print_status "Downloading $archive_name..."
    fetch "$url" "$TMP_DIR/toolbox.tar.gz"
    if ! echo "$checksum  $TMP_DIR/toolbox.tar.gz" | sha256sum --check --status; then
        print_error "Checksum mismatch for JetBrains Toolbox. Not installing it."
        exit 1
    fi

    mkdir -p "$TOOLBOX_DIR"
    tar -xzf "$TMP_DIR/toolbox.tar.gz" -C "$TOOLBOX_DIR" --strip-components=1
    if [ ! -x "$TOOLBOX_BIN" ]; then
        print_error "JetBrains Toolbox was not found in the downloaded archive"
        exit 1
    fi
    print_success "JetBrains Toolbox installed in $TOOLBOX_DIR"
}

print_header "Installing $MODULE_NAME"

require_normal_user
require_amd64

if [ -x "$TOOLBOX_BIN" ]; then
    print_success "JetBrains Toolbox is already installed. It updates itself."
else
    ensure_package_tools
    install_toolbox
fi

print_header "Next Steps"
print_warning "Please complete the following manually:"
print_warning "1. Start Toolbox once, which also adds it to your applications menu: $TOOLBOX_BIN"
print_warning "2. Install IntelliJ IDEA and DataGrip from its window"
print_snap_cleanup intellij-idea-ultimate datagrip

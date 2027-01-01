#!/bin/bash

# Exit on any error
set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
MODULE_NAME="deb-packages"

# shellcheck source=../scripts/package-lib.sh
. "$SCRIPT_DIR/../scripts/package-lib.sh"

if [ "${1:-}" != "--update" ]; then
    skip_in_docker
fi

GLPI_SERVER="https://glpi.itsf.io/front/inventory.php"
GLPI_CONFIG="/etc/glpi-agent/conf.d/dotfiles.cfg"

FAILED=()

# --update: upgrade what is already installed, and install nothing new.
# glab is installed by the gitlab-cli module but is updated here with the rest.
update_installed() {
    local package

    print_header "Updating packages installed from .deb files"
    for package in zoom bruno glpi-agent glab; do
        if deb_installed "$package"; then
            install_latest_deb "$package" || FAILED+=("$package")
        fi
    done

    if [ "${#FAILED[@]}" -gt 0 ]; then
        print_error "Not updated: ${FAILED[*]}"
        exit 1
    fi
    print_success "Packages installed from .deb files are up to date"
}

install_glpi_agent() {
    local snap_stopped=false
    local changed=false

    deb_installed "glpi-agent" || changed=true

    # Two running agents could report this machine twice.
    if command_exists snap && snap services glpi-agent 2>/dev/null |
        awk 'NR > 1 && ($2 == "enabled" || $3 == "active") { found = 1 } END { exit !found }'; then
        print_status "Stopping the GLPI agent snap, so that only one agent reports this machine..."
        sudo snap stop --disable glpi-agent || return 1
        snap_stopped=true
    fi

    # Written before the package is installed, so the service starts with it.
    if [ "$(cat "$GLPI_CONFIG" 2>/dev/null)" != "server = $GLPI_SERVER" ]; then
        sudo mkdir -p "$(dirname "$GLPI_CONFIG")" || return 1
        echo "server = $GLPI_SERVER" | sudo tee "$GLPI_CONFIG" >/dev/null || return 1
        changed=true
    fi

    if ! install_latest_deb "glpi-agent"; then
        if [ "$snap_stopped" = true ] && ! deb_installed "glpi-agent"; then
            print_warning "Starting the GLPI agent snap again"
            sudo snap start --enable glpi-agent || true
        fi
        return 1
    fi

    if is_docker; then
        print_warning "Running in Docker environment. Not sending an inventory to GLPI."
        return 0
    fi

    if [ "$changed" = true ]; then
        sudo systemctl restart glpi-agent || print_warning "Could not restart the GLPI agent service"
        print_status "Sending a first inventory to GLPI..."
        # Full path: sudo could otherwise pick the snap.
        sudo /usr/bin/glpi-agent --force ||
            print_warning "Inventory not sent. The agent service will try again later."
    fi
}

if [ "${1:-}" = "--update" ] && [ "$(dpkg --print-architecture)" != "amd64" ]; then
    print_warning "These packages are only supported on amd64, nothing to update"
    exit 0
fi
require_amd64

if ! sudo -n true 2>/dev/null; then
    print_warning "This script requires sudo privileges. You may be prompted for your password."
fi

ensure_package_tools

if [ "${1:-}" = "--update" ]; then
    update_installed
    exit 0
fi

print_header "Installing $MODULE_NAME configuration"

apt_get update || print_warning "Some repositories could not be refreshed"

install_latest_deb "zoom" || FAILED+=("zoom")
install_latest_deb "bruno" || FAILED+=("bruno")
install_glpi_agent || FAILED+=("glpi-agent")

print_header "Next Steps"
print_snap_cleanup zoom-client bruno glpi-agent
print_warning "These packages have no APT repository: './install.sh --update' upgrades them, 'apt upgrade' does not"

if [ "${#FAILED[@]}" -gt 0 ]; then
    print_error "Not installed: ${FAILED[*]}. Run this module again to retry."
    exit 1
else
    print_success "$MODULE_NAME installation completed successfully!"
fi

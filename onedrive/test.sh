#!/bin/bash

# Exit on error
set -e

# Script directory and module info
SCRIPT_DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" && pwd )"
MODULE_NAME="onedrive"

# Catppuccin Mocha color scheme
# Base colors
BASE="\033[0m"
TEXT="\033[38;2;205;214;244m"      # Text
SUBTEXT="\033[38;2;166;173;200m"   # Subtext
OVERLAY="\033[38;2;108;112;134m"   # Overlay
SURFACE="\033[38;2;49;50;68m"      # Surface
BASE_COLOR="\033[38;2;30;30;46m"   # Base
MANTLE="\033[38;2;24;24;37m"       # Mantle
CRUST="\033[38;2;17;17;27m"        # Crust

# Accent colors
RED="\033[38;2;243;139;168m"       # Red
GREEN="\033[38;2;166;227;161m"     # Green
YELLOW="\033[38;2;249;226;175m"    # Yellow
BLUE="\033[38;2;137;180;250m"      # Blue
PINK="\033[38;2;245;194;231m"      # Pink
MAUVE="\033[38;2;203;166;247m"     # Mauve
TEAL="\033[38;2;148;226;213m"      # Teal

# Print functions
print_status() {
    echo -e "${BLUE}[i]${BASE} $1"
}

print_success() {
    echo -e "${GREEN}[✓]${BASE} $1"
}

print_error() {
    echo -e "${RED}[✗]${BASE} $1"
}

print_warning() {
    echo -e "${YELLOW}[!]${BASE} $1"
}

print_header() {
    echo -e "\n${MAUVE}=== $1 ===${BASE}\n"
}

KEYRING_FILE="/usr/share/keyrings/obs-onedrive.gpg"
SOURCES_FILE="/etc/apt/sources.list.d/onedrive.list"

# Test functions
test_package_installed() {
    print_status "Testing package installation: onedrive"

    if dpkg-query -W -f='${Status}' onedrive 2>/dev/null | grep -q "install ok installed"; then
        print_success "onedrive is installed"
    else
        print_error "onedrive is not installed"
        return 1
    fi
}

test_obs_repository() {
    print_status "Testing OBS repository..."

    if [ -f "$KEYRING_FILE" ]; then
        print_success "OBS signing key exists ($KEYRING_FILE)"
    else
        print_error "OBS signing key not found at $KEYRING_FILE"
        return 1
    fi

    if [ -f "$SOURCES_FILE" ] && grep -q "debian-ubuntu-onedrive" "$SOURCES_FILE"; then
        print_success "OBS repository is configured ($SOURCES_FILE)"
    else
        print_error "OBS repository not configured in $SOURCES_FILE"
        return 1
    fi
}

test_onedrive_command() {
    print_status "Testing onedrive command..."

    if command -v onedrive >/dev/null 2>&1; then
        print_success "onedrive command is available"
        onedrive --version
    else
        print_error "onedrive command is not available"
        return 1
    fi
}

# Main test execution
print_header "Testing $MODULE_NAME configuration"

if [ "$(uname -s)" != "Linux" ]; then
    print_warning "OneDrive module is Linux-only, skipping tests"
    exit 0
fi

test_package_installed
test_obs_repository
test_onedrive_command

print_success "Testing completed!"
print_warning "Please verify the following manually:"
print_warning "1. Client is authenticated: ls ~/.config/onedrive/refresh_token"
print_warning "2. Background sync is running: systemctl --user status onedrive"

#!/bin/bash

# Exit on any error
set -e

# Script directory and module info
SCRIPT_DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" && pwd )"
BACKUP_DIR="$SCRIPT_DIR/../backup"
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

command_exists() {
    command -v "$1" >/dev/null 2>&1
}

package_installed() {
    dpkg-query -W -f='${Status}' "$1" 2>/dev/null | grep -q "install ok installed"
}

# OneDrive client by abraunegg (https://github.com/abraunegg/onedrive).
# The Ubuntu universe package is outdated and unsupported upstream: the client is
# installed from the openSUSE Build Service (OBS) repository maintained for Debian/Ubuntu.
OBS_BASE_URL="https://download.opensuse.org/repositories/home:/npreining:/debian-ubuntu-onedrive"
KEYRING_FILE="/usr/share/keyrings/obs-onedrive.gpg"
SOURCES_FILE="/etc/apt/sources.list.d/onedrive.list"
ERRANT_SERVICE_LINK="/etc/systemd/user/default.target.wants/onedrive.service"

# Print module header
print_header "Installing $MODULE_NAME configuration"

if [ "$(uname -s)" != "Linux" ]; then
    print_warning "OneDrive module is Linux-only, skipping"
    exit 0
fi

# Check if we have sudo privileges
if ! sudo -n true 2>/dev/null; then
    print_warning "This script requires sudo privileges. You may be prompted for your password."
fi

# Detect Ubuntu release (the OBS repository path is per release: xUbuntu_24.04, xUbuntu_26.04)
UBUNTU_VERSION="$(. /etc/os-release && echo "${VERSION_ID:-}")"
case "$UBUNTU_VERSION" in
    24.04|26.04)
        print_success "Ubuntu $UBUNTU_VERSION detected"
        ;;
    "")
        print_error "Unable to detect the Ubuntu version from /etc/os-release"
        exit 1
        ;;
    *)
        print_warning "Ubuntu $UBUNTU_VERSION is not validated by these dotfiles, trying xUbuntu_$UBUNTU_VERSION"
        ;;
esac

ARCH="$(dpkg --print-architecture)"
REPO_URL="$OBS_BASE_URL/xUbuntu_${UBUNTU_VERSION}/"

# Already installed from the OBS repository: nothing to do
if package_installed onedrive && [ -f "$SOURCES_FILE" ] && [ -f "$KEYRING_FILE" ]; then
    print_success "OneDrive is already installed from the OBS repository"
    onedrive --version
    exit 0
fi

# Check for required dependencies
print_status "Checking dependencies..."
for cmd in wget gpg dpkg; do
    if ! command_exists "$cmd"; then
        print_error "$cmd is not available. Please install it first."
        exit 1
    fi
done
print_success "Dependencies are available"

# Remove the outdated client shipped by Ubuntu (or the dead yann1ck PPA).
# Only the package is removed: ~/.config/onedrive and ~/OneDrive are kept.
remove_distro_package() {
    if ls /etc/apt/sources.list.d/ 2>/dev/null | grep -qi "yann1ck"; then
        print_warning "Removing the obsolete yann1ck/onedrive PPA..."
        sudo add-apt-repository --remove -y ppa:yann1ck/onedrive
    fi

    if package_installed onedrive; then
        print_warning "Removing the outdated distribution onedrive package (config and data are kept)..."
        sudo apt-get remove -y onedrive
    fi

    # The distribution package leaves a systemd user symlink that would start the client for every user
    if [ -L "$ERRANT_SERVICE_LINK" ]; then
        print_status "Removing errant systemd symlink $ERRANT_SERVICE_LINK"
        sudo rm -f "$ERRANT_SERVICE_LINK"
    fi
}

# Add the OBS signing key and repository
add_obs_repository() {
    print_status "Adding the OBS onedrive repository for xUbuntu_$UBUNTU_VERSION..."

    wget -qO - "${REPO_URL}Release.key" | gpg --dearmor | sudo tee "$KEYRING_FILE" > /dev/null
    echo "deb [arch=$ARCH signed-by=$KEYRING_FILE] $REPO_URL ./" | sudo tee "$SOURCES_FILE" > /dev/null

    print_success "OBS repository added ($SOURCES_FILE)"
}

# Install the client
install_onedrive() {
    print_status "Installing onedrive..."
    sudo apt-get update
    sudo apt-get install -y --no-install-recommends --no-install-suggests onedrive
}

# Verify installation
verify_installation() {
    print_status "Verifying OneDrive installation..."

    if command_exists onedrive; then
        print_success "OneDrive is properly installed"
        onedrive --version
    else
        print_error "OneDrive installation verification failed"
        exit 1
    fi
}

# Main installation process
print_status "Starting OneDrive installation..."

remove_distro_package
add_obs_repository
install_onedrive
verify_installation

print_success "$MODULE_NAME installation completed successfully!"

# Display next steps
print_header "Next Steps"
print_warning "Please complete the following manually:"
print_warning "1. Authenticate the client (opens a Microsoft login URL):"
print_warning "   onedrive"
print_warning "2. Test without changing anything:"
print_warning "   onedrive --sync --verbose --dry-run"
print_warning "3. Start the background sync for your user:"
print_warning "   systemctl --user enable --now onedrive"

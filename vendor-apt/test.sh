#!/bin/bash

# Exit on error
set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
MODULE_NAME="vendor-apt"

# shellcheck source=../scripts/package-lib.sh
. "$SCRIPT_DIR/../scripts/package-lib.sh"

skip_in_docker

FAILURES=0

test_package() {
    if deb_installed "$1"; then
        print_success "$1 is installed ($(deb_upstream_version "$1"))"
    else
        print_error "$1 is not installed"
        FAILURES=$((FAILURES + 1))
    fi
}

test_repository() {
    if apt_repo_configured "$2" "${3:-}"; then
        print_success "$1 repository is configured"
    else
        print_error "$1 repository is not configured"
        FAILURES=$((FAILURES + 1))
    fi
}

print_header "Testing $MODULE_NAME configuration"

test_repository "Brave" "https://brave-browser-apt-release.s3.brave.com"
test_repository "Signal" "https://updates.signal.org/desktop/apt"
test_repository "Spotify" "https://repository.spotify.com"
test_repository "Freelens" "https://github.com/freelensapp/freelens/releases/latest/download"
test_repository "Claude Desktop" "https://downloads.claude.ai/claude-desktop/apt/stable"

# Same version as in install.sh
TELEPORT_MAJOR="$(sed -nE 's/^TELEPORT_MAJOR="([0-9]+)"$/\1/p' "$SCRIPT_DIR/install.sh")"
test_repository "Teleport v$TELEPORT_MAJOR" "https://apt.releases.teleport.dev/ubuntu" "stable/v$TELEPORT_MAJOR"

for package in brave-browser signal-desktop spotify-client freelens claude-desktop teleport-connect; do
    test_package "$package"
done

TELEPORT_VERSION="$(deb_upstream_version teleport-connect)"
if [ "${TELEPORT_VERSION%%.*}" != "$TELEPORT_MAJOR" ]; then
    print_error "teleport-connect should be v$TELEPORT_MAJOR, found: ${TELEPORT_VERSION:-none}"
    FAILURES=$((FAILURES + 1))
fi
if command_exists tsh; then
    print_success "tsh is available"
else
    print_error "tsh is not available"
    FAILURES=$((FAILURES + 1))
fi

if [ "$FAILURES" -gt 0 ]; then
    print_error "$FAILURES test(s) failed"
    exit 1
fi
print_success "Testing completed!"

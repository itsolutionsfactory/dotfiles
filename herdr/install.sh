#!/bin/bash

# Exit on any error
set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
MODULE_NAME="herdr"

# shellcheck source=../scripts/package-lib.sh
. "$SCRIPT_DIR/../scripts/package-lib.sh"

HERDR_BIN="$HOME/.local/bin/herdr"

print_header "Installing $MODULE_NAME"

require_normal_user

if [ -x "$HERDR_BIN" ]; then
    print_success "$("$HERDR_BIN" --version) is already installed. Update it with 'herdr update'."
elif command_exists herdr; then
    print_warning "herdr is already installed another way: $(command -v herdr)"
    print_warning "Leaving it unchanged"
else
    if ! command_exists curl; then
        if [ "$(uname -s)" = "Darwin" ]; then
            print_error "curl is required to install herdr"
            exit 1
        fi
        ensure_package_tools
    fi

    # Download first, so that a broken download is never run half-way. The
    # official installer then checks the SHA-256 of the binary.
    INSTALLER="$(mktemp)"
    trap 'rm -f "$INSTALLER"' EXIT
    fetch "https://herdr.dev/install.sh" "$INSTALLER"
    HERDR_INSTALL_DIR="$HOME/.local/bin" sh "$INSTALLER"

    if ! "$HERDR_BIN" --version >/dev/null; then
        print_error "herdr installation could not be verified"
        exit 1
    fi
    print_success "$("$HERDR_BIN" --version) installed"
fi

print_header "Next Steps"
case ":$PATH:" in
    *":$HOME/.local/bin:"*) ;;
    *) print_warning "Add $HOME/.local/bin to your PATH" ;;
esac
print_warning "Run 'herdr' to start or attach to a session"

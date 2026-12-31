#!/bin/bash

# Exit on any error
set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
MODULE_NAME="claude-code"

# shellcheck source=../scripts/package-lib.sh
. "$SCRIPT_DIR/../scripts/package-lib.sh"

CLAUDE_BIN="$HOME/.local/bin/claude"

print_header "Installing $MODULE_NAME"

require_normal_user

if [ -x "$CLAUDE_BIN" ]; then
    print_success "Claude Code is already installed. It updates itself."
elif command_exists claude; then
    print_warning "Claude Code is already installed another way: $(command -v claude)"
    print_warning "Leaving it unchanged"
else
    ensure_package_tools

    # Download first, so that a broken download is never run half-way.
    INSTALLER="$(mktemp)"
    trap 'rm -f "$INSTALLER"' EXIT
    fetch "https://claude.ai/install.sh" "$INSTALLER"
    bash "$INSTALLER"

    if [ ! -x "$CLAUDE_BIN" ]; then
        print_error "Claude Code installation could not be verified"
        exit 1
    fi
    print_success "Claude Code installed: $("$CLAUDE_BIN" --version)"
fi

print_header "Next Steps"
case ":$PATH:" in
    *":$HOME/.local/bin:"*) ;;
    *) print_warning "Add $HOME/.local/bin to your PATH" ;;
esac
print_warning "Run 'claude' in a project directory to sign in"

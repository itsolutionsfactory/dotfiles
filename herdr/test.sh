#!/bin/bash

# Exit on error
set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
MODULE_NAME="herdr"

# shellcheck source=../scripts/package-lib.sh
. "$SCRIPT_DIR/../scripts/package-lib.sh"

print_header "Testing $MODULE_NAME"

if [ "${DOTFILES_TEST_MODE:-0}" = "1" ]; then
    # Portable mode (CI): the module installs a binary and stows nothing
    print_success "Portable $MODULE_NAME tests completed"
    exit 0
fi

HERDR_BIN="$HOME/.local/bin/herdr"
if [ ! -x "$HERDR_BIN" ]; then
    HERDR_BIN="$(command -v herdr || true)"
fi
if [ -z "$HERDR_BIN" ] || ! "$HERDR_BIN" --version; then
    print_error "herdr is not installed or does not start"
    exit 1
fi
print_success "herdr works"

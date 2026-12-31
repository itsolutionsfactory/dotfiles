#!/bin/bash

# Exit on error
set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
MODULE_NAME="claude-code"

# shellcheck source=../scripts/package-lib.sh
. "$SCRIPT_DIR/../scripts/package-lib.sh"

print_header "Testing $MODULE_NAME"

CLAUDE_BIN="$HOME/.local/bin/claude"
if [ ! -x "$CLAUDE_BIN" ]; then
    CLAUDE_BIN="$(command -v claude || true)"
fi
if [ -z "$CLAUDE_BIN" ] || ! "$CLAUDE_BIN" --version; then
    print_error "Claude Code is not installed or does not start"
    exit 1
fi
print_success "Claude Code works"

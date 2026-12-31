#!/bin/bash

# Exit on error
set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
MODULE_NAME="jetbrains-toolbox"

# shellcheck source=../scripts/package-lib.sh
. "$SCRIPT_DIR/../scripts/package-lib.sh"

skip_in_docker

TOOLBOX_BIN="$HOME/.local/share/JetBrains/Toolbox/bin/jetbrains-toolbox"

print_header "Testing $MODULE_NAME"

if [ ! -x "$TOOLBOX_BIN" ]; then
    print_error "JetBrains Toolbox is not installed"
    exit 1
fi
print_success "JetBrains Toolbox is installed"
print_warning "Please verify manually that IntelliJ IDEA and DataGrip start from Toolbox"

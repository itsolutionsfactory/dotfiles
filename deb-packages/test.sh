#!/bin/bash

# Exit on error
set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
MODULE_NAME="deb-packages"

# shellcheck source=../scripts/package-lib.sh
. "$SCRIPT_DIR/../scripts/package-lib.sh"

skip_in_docker

GLPI_CONFIG="/etc/glpi-agent/conf.d/dotfiles.cfg"
FAILURES=0

print_header "Testing $MODULE_NAME configuration"

for package in zoom bruno glpi-agent; do
    if deb_installed "$package"; then
        print_success "$package is installed ($(deb_upstream_version "$package"))"
    else
        print_error "$package is not installed"
        FAILURES=$((FAILURES + 1))
    fi
done

if grep -q '^server = https://' "$GLPI_CONFIG" 2>/dev/null; then
    print_success "GLPI server is configured"
else
    print_error "GLPI server is not configured in $GLPI_CONFIG"
    FAILURES=$((FAILURES + 1))
fi

if command_exists snap && snap services glpi-agent 2>/dev/null |
    awk 'NR > 1 && ($2 == "enabled" || $3 == "active") { found = 1 } END { exit !found }'; then
    print_error "The GLPI agent snap is still enabled: this machine could be reported twice"
    FAILURES=$((FAILURES + 1))
fi

if is_docker; then
    print_warning "Running in Docker environment. Skipping the GLPI service test."
elif systemctl is-active --quiet glpi-agent; then
    print_success "GLPI agent service is running"
else
    print_error "GLPI agent service is not running"
    FAILURES=$((FAILURES + 1))
fi

if [ "$FAILURES" -gt 0 ]; then
    print_error "$FAILURES test(s) failed"
    exit 1
fi
print_success "Testing completed!"

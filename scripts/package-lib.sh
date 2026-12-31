#!/bin/bash

# Shared helpers for the Ubuntu modules that install software from vendor APT
# repositories or from downloaded .deb files. Source this file, do not run it.
# shellcheck disable=SC2034  # Colors and DEB_* are used by the sourcing scripts

BASE="\033[0m"
SUBTEXT="\033[38;2;166;173;200m"
RED="\033[38;2;243;139;168m"
GREEN="\033[38;2;166;227;161m"
YELLOW="\033[38;2;249;226;175m"
BLUE="\033[38;2;137;180;250m"
MAUVE="\033[38;2;203;166;247m"

print_status() { echo -e "${BLUE}[i]${BASE} $1"; }
print_success() { echo -e "${GREEN}[✓]${BASE} $1"; }
print_error() { echo -e "${RED}[✗]${BASE} $1"; }
print_warning() { echo -e "${YELLOW}[!]${BASE} $1"; }
print_header() { echo -e "\n${MAUVE}=== $1 ===${BASE}\n"; }

command_exists() {
    command -v "$1" >/dev/null 2>&1
}

is_docker() {
    [ -f /.dockerenv ] || grep -q docker /proc/1/cgroup 2>/dev/null
}

# Desktop apps are pointless in the Docker test harness. Set
# DOTFILES_DOCKER_FULL=1 to install them anyway, to test these modules.
skip_in_docker() {
    if is_docker && [ "${DOTFILES_DOCKER_FULL:-0}" != "1" ]; then
        print_warning "Running in Docker environment. Skipping $MODULE_NAME."
        exit 0
    fi
}

require_amd64() {
    if [ "$(dpkg --print-architecture)" != "amd64" ]; then
        print_error "This module only supports amd64"
        exit 1
    fi
}

require_normal_user() {
    if [ "$EUID" -eq 0 ]; then
        print_error "Please do not run this script as root: it installs into your home directory"
        exit 1
    fi
}

# apt-get with retries for interrupted or corrupted downloads.
apt_get() {
    sudo apt-get -o Acquire::Retries=3 "$@"
}

# fetch URL [FILE]: HTTPS download with retries, to FILE or to standard output.
# Goes through a file, so that a retry never repeats a partial output.
fetch() {
    local output="${2:-}"
    local result=0

    if [ -n "$output" ]; then
        curl -fsSL --proto '=https' --retry 5 --retry-all-errors -o "$output" "$1"
        return
    fi
    output="$(mktemp)" || return 1
    fetch "$1" "$output" && cat "$output" || result=1
    rm -f "$output"
    return "$result"
}

# Install the tools the helpers below rely on.
ensure_package_tools() {
    local missing=()
    command_exists curl || missing+=("curl")
    command_exists jq || missing+=("jq")
    command_exists gpg || missing+=("gnupg")
    [ -f /etc/ssl/certs/ca-certificates.crt ] || missing+=("ca-certificates")

    if [ "${#missing[@]}" -gt 0 ]; then
        print_status "Installing required tools: ${missing[*]}"
        apt_get update
        apt_get install -y "${missing[@]}"
    fi
}

# --- Installed packages ------------------------------------------------------

# Only looks at dpkg, so a copy installed through snap does not count.
deb_installed() {
    [ "$(dpkg-query -W -f='${db:Status-Status}' "$1" 2>/dev/null)" = "installed" ]
}

# Upstream version, without the Debian epoch and revision (1:1.22-1 -> 1.22).
deb_upstream_version() {
    dpkg-query -W -f='${Version}' "$1" 2>/dev/null | sed -E 's/^[0-9]+://; s/-[^-]*$//'
}

# Print the commands that remove leftover snaps. Never removes anything.
print_snap_cleanup() {
    local name
    local found=()

    command_exists snap || return 0
    for name in "$@"; do
        if snap list "$name" >/dev/null 2>&1; then
            found+=("$name")
        fi
    done
    [ "${#found[@]}" -gt 0 ] || return 0

    print_warning "These apps are still installed as snaps: ${found[*]}"
    print_warning "Check the new versions first. Removing a snap also removes its data in ~/snap/<name>."
    for name in "${found[@]}"; do
        print_warning "   sudo snap remove $name"
    done
}

# --- APT repositories --------------------------------------------------------

# Can APT read its sources? One conflicting entry is enough to block it.
apt_sources_ok() {
    apt-get indextargets --no-release-info >/dev/null 2>&1
}

# apt_repo_configured URI [COMPONENT]: is an enabled source already using it?
# --no-release-info includes the sources that were never refreshed.
apt_repo_configured() {
    # shellcheck disable=SC2016  # $(...) is apt's own format syntax
    apt-get indextargets --no-release-info --format '$(REPO_URI) $(COMPONENT)' 2>/dev/null |
        awk -v uri="${1%/}" -v component="${2:-}" '
            { sub(/\/$/, "", $1) }
            $1 == uri && (component == "" || $2 == component) { found = 1 }
            END { exit !found }
        '
}

# verify_key_fingerprints FILE "FPR [FPR...]": every primary key in the file
# must be one we expect, and there must be at least one.
verify_key_fingerprints() {
    local file="$1"
    local expected=" $2 "
    local fingerprint
    local fingerprints

    fingerprints="$(gpg --show-keys --with-colons "$file" 2>/dev/null |
        awk -F: '/^pub/ { primary = 1 } /^fpr/ && primary { print $10; primary = 0 }')"
    [ -n "$fingerprints" ] || return 1

    for fingerprint in $fingerprints; do
        case "$expected" in
            *" $fingerprint "*) ;;
            *)
                print_error "Unexpected signing key: $fingerprint"
                return 1
                ;;
        esac
    done
}

# remove_apt_repo NAME: remove the files that add_apt_repo created.
remove_apt_repo() {
    sudo rm -f "/etc/apt/sources.list.d/dotfiles-$1.list" \
        "/etc/apt/keyrings/dotfiles-$1.asc" "/etc/apt/keyrings/dotfiles-$1.gpg"
}

# Refresh a single source file, and fail if it cannot be fetched and verified.
refresh_apt_source() {
    apt_get update \
        -o Dir::Etc::sourcelist="$1" -o Dir::Etc::sourceparts=- \
        -o APT::Get::List-Cleanup=0 -o APT::Update::Error-Mode=any
}

# add_apt_repo NAME URI SUITE COMPONENT KEY_URL "FINGERPRINTS" [KEYRING]
# KEYRING is only for packages that ship their own source file: using the same
# keyring path avoids a conflict between the two.
# COMPONENT is empty for a flat repository (SUITE is then a path such as ./).
# Does nothing if the repository is already configured under any file name.
# Our files are prefixed with "dotfiles-" so they never collide with the ones
# that some packages ship. The one-line format matters: the Spotify package
# only recognizes that one, and would otherwise add a duplicate.
add_apt_repo() {
    local name="$1" uri="$2" suite="$3" component="$4" key_url="$5" fingerprints="$6" keyring="${7:-}"
    local source_file="/etc/apt/sources.list.d/dotfiles-$name.list"
    local key_tmp

    if ! apt_sources_ok; then
        print_error "APT cannot read its sources. Run 'sudo apt-get update' to see why, and fix that first."
        return 1
    fi
    if apt_repo_configured "$uri" "$component"; then
        print_success "$name repository is already configured"
        return 0
    fi

    print_status "Adding the $name repository..."
    key_tmp="$(mktemp)" || return 1
    if ! fetch "$key_url" "$key_tmp"; then
        print_error "Failed to download the $name signing key"
        rm -f "$key_tmp"
        return 1
    fi
    if ! verify_key_fingerprints "$key_tmp" "$fingerprints"; then
        print_error "The $name signing key is not the expected one. Repository not added."
        print_error "If the vendor changed its key, check it on their site and update this module."
        rm -f "$key_tmp"
        return 1
    fi

    # APT chooses the key format from the file extension.
    if [ -n "$keyring" ]; then
        :
    elif grep -q "BEGIN PGP" "$key_tmp"; then
        keyring="/etc/apt/keyrings/dotfiles-$name.asc"
    else
        keyring="/etc/apt/keyrings/dotfiles-$name.gpg"
    fi
    if ! sudo install -D -m 0644 "$key_tmp" "$keyring"; then
        rm -f "$key_tmp"
        return 1
    fi
    rm -f "$key_tmp"

    echo "deb [arch=amd64 signed-by=$keyring] $uri $suite${component:+ $component}" |
        sudo tee "$source_file" >/dev/null || return 1
    if ! apt_sources_ok; then
        print_error "The $name repository conflicts with an existing source. Removing it again."
        remove_apt_repo "$name"
        return 1
    fi
    # A source that APT rejects makes every later "apt-get update" fail.
    if ! refresh_apt_source "$source_file"; then
        print_error "The $name repository could not be fetched and verified. Removing it again."
        remove_apt_repo "$name"
        return 1
    fi
    print_success "$name repository added"
}

# drop_duplicate_repo NAME URI: some packages, such as Freelens, install their
# own source file. Remove ours if the repository stays configured without it.
drop_duplicate_repo() {
    local source_file="/etc/apt/sources.list.d/dotfiles-$1.list"

    [ -f "$source_file" ] || return 0
    sudo mv "$source_file" "$source_file.disabled" || return 1
    if apt_repo_configured "$2"; then
        sudo rm -f "$source_file.disabled" "/etc/apt/keyrings/dotfiles-$1.asc" "/etc/apt/keyrings/dotfiles-$1.gpg"
        print_status "The package manages the $1 repository itself"
    else
        sudo mv "$source_file.disabled" "$source_file"
    fi
}

# --- Latest .deb releases ----------------------------------------------------

# github_deb REPO ASSET_REGEX: set DEB_VERSION, DEB_URL and DEB_SHA256.
github_deb() {
    local release asset
    release="$(fetch "https://api.github.com/repos/$1/releases/latest")" || return 1
    asset="$(jq -c --arg re "$2" '[.assets[] | select(.name | test($re))][0] // empty' <<<"$release")"
    [ -n "$asset" ] || return 1

    DEB_VERSION="$(jq -r '.tag_name | ltrimstr("v")' <<<"$release")"
    DEB_URL="$(jq -r '.browser_download_url' <<<"$asset")"
    DEB_SHA256="$(jq -r '.digest // "" | ltrimstr("sha256:")' <<<"$asset")"
    [ -n "$DEB_SHA256" ]
}

# resolve_latest_deb PACKAGE: set DEB_VERSION, DEB_URL and DEB_SHA256.
resolve_latest_deb() {
    local release base file

    DEB_VERSION=""
    DEB_URL=""
    DEB_SHA256=""

    case "$1" in
        bruno)
            github_deb "usebruno/bruno" '^bruno_.*_amd64_linux\.deb$' || return 1
            ;;
        glpi-agent)
            github_deb "glpi-project/glpi-agent" '^glpi-agent_.*_all\.deb$' || return 1
            ;;
        glab)
            release="$(fetch "https://gitlab.com/api/v4/projects/gitlab-org%2Fcli/releases/permalink/latest")" || return 1
            DEB_VERSION="$(jq -r '.tag_name // "" | ltrimstr("v")' <<<"$release")"
            [ -n "$DEB_VERSION" ] || return 1
            base="https://gitlab.com/gitlab-org/cli/-/releases/v$DEB_VERSION/downloads"
            file="glab_${DEB_VERSION}_linux_amd64.deb"
            DEB_URL="$base/$file"
            DEB_SHA256="$(fetch "$base/checksums.txt" | awk -v file="$file" '$2 == file { print $1 }')"
            [ -n "$DEB_SHA256" ] || return 1
            ;;
        zoom)
            # The "latest" link redirects to a URL that contains the version.
            # Zoom publishes no checksum, so this relies on HTTPS. The signature
            # inside the .deb is not checked.
            DEB_URL="$(curl -fsSIL --proto '=https' --retry 5 --retry-all-errors -o /dev/null -w '%{url_effective}' "https://zoom.us/client/latest/zoom_amd64.deb")" || return 1
            DEB_VERSION="$(sed -nE 's#^https://[^/]+\.zoom\.us/prod/([0-9.]+)/zoom_amd64\.deb$#\1#p' <<<"$DEB_URL")"
            [ -n "$DEB_VERSION" ] || return 1
            ;;
        *)
            print_error "No download source is defined for $1"
            return 1
            ;;
    esac
}

# install_latest_deb PACKAGE: install or upgrade it, unless already current.
install_latest_deb() {
    local package="$1"
    local installed tmp_dir deb_file
    local result=0

    if ! resolve_latest_deb "$package"; then
        print_error "Could not find the latest $package release"
        return 1
    fi

    if deb_installed "$package"; then
        installed="$(deb_upstream_version "$package")"
        if dpkg --compare-versions "$installed" ge "$DEB_VERSION"; then
            print_success "$package $installed is up to date"
            return 0
        fi
        print_status "Upgrading $package from $installed to $DEB_VERSION..."
    else
        print_status "Installing $package $DEB_VERSION..."
    fi

    tmp_dir="$(mktemp -d)" || return 1
    chmod 755 "$tmp_dir" # APT reads the file as its own unprivileged user
    deb_file="$tmp_dir/$package.deb"

    if ! fetch "$DEB_URL" "$deb_file"; then
        print_error "Failed to download $package"
        result=1
    elif [ -n "$DEB_SHA256" ] && ! echo "$DEB_SHA256  $deb_file" | sha256sum --check --status; then
        print_error "Checksum mismatch for $package. Not installing it."
        result=1
    elif [ "$(dpkg-deb -f "$deb_file" Package 2>/dev/null)" != "$package" ]; then
        print_error "The downloaded file is not the $package package. Not installing it."
        result=1
    elif ! apt_get install -y "$deb_file"; then
        print_error "Failed to install $package"
        result=1
    else
        print_success "$package $DEB_VERSION installed"
    fi

    rm -rf "$tmp_dir"
    return "$result"
}

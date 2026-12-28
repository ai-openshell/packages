#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0

set -euo pipefail

package_manager() {
    if [[ $(uname -s) == Darwin ]]; then
        echo brew
    elif command -v apt-get >/dev/null; then
        echo apt-get
    elif command -v dnf >/dev/null; then
        echo dnf
    fi
}

sha256_check() {
    if command -v sha256sum >/dev/null; then
        sha256sum --check -
    else
        shasum -a 256 --check -
    fi
}

download_package() {
    local file=$1
    local package=${file##*/}
    local repo=ai-openshell/packages
    local download release digest

    if [[ -n ${VERSION:-} ]]; then
        download=download/v$VERSION
        release=tags/v$VERSION
    elif [[ ${CHANNEL:-} == pre ]]; then
        download=download/prereleases
        release=tags/prereleases
    elif [[ -z ${CHANNEL:-} ]]; then
        download=latest/download
        release=latest
    else
        echo "There is no '$CHANNEL' channel." >&2
        exit 1
    fi

    curl -fsSL "https://github.com/$repo/releases/$download/$package" -o "$file"

    if command -v gh >/dev/null; then
        digest=$(gh api --hostname github.com "repos/$repo/releases/$release" \
            --jq ".assets[] | select(.name == \"$package\") | .digest")
        printf '%s  %s\n' "${digest#sha256:}" "$file" | sha256_check
    fi
}

install_package() (
    manager=$1
    package=$2
    tmp=$(mktemp -d)
    trap 'rm -rf "$tmp"' EXIT

    if [[ $manager == apt-get ]]; then
        chmod 755 "$tmp"  # Let apt's _apt user read the package.
    fi

    download_package "$tmp/$package"
    "$manager" install -y "$tmp/$package"
)

install_deb() {
    local arch
    arch=$(dpkg --print-architecture)
    install_package apt-get "openshell_$arch.deb"
}

install_rpm() {
    local arch
    case "$(uname -m)" in
        x86_64) arch=amd64 ;;
        aarch64) arch=arm64 ;;
        *) echo "Unsupported RPM architecture." >&2; exit 1 ;;
    esac
    install_package dnf "openshell_$arch.rpm"
}

# Homebrew installs formulae from taps and refuses to run as root, so the
# release's formula goes into a local tap. The tap keeps the name of the one
# that earlier installers created, so existing installs upgrade in place.
install_brew() (
    local tap=nvidia/openshell
    local formula=openshell
    local dir installed tap_dir

    if [[ $(uname -m) != arm64 ]]; then
        echo "OpenShell on macOS needs Apple silicon." >&2
        exit 1
    fi
    if ! command -v brew >/dev/null; then
        echo "Homebrew is required. Install it from https://brew.sh." >&2
        exit 1
    fi

    # Homebrew's own openshell has the same name and installs the same
    # binaries, so tell the two apart by their full names.
    installed=$(brew list --formula --full-name)
    if grep -qx "$formula" <<<"$installed"; then
        echo "Homebrew's own openshell formula is installed and conflicts with this one." >&2
        echo "Remove it with 'brew uninstall $formula', then run this script again." >&2
        exit 1
    fi

    dir=$(mktemp -d)
    trap 'rm -rf "$dir"' EXIT
    download_package "$dir/openshell.rb"

    if ! brew tap-info "$tap" >/dev/null 2>&1; then
        brew tap-new --no-git "$tap" >/dev/null
    fi
    tap_dir=$(brew --repository "$tap")
    # Earlier installers made this tap without git. A tap with a repository
    # would have its tracked formula overwritten, and brew update could undo it.
    if [[ -e $tap_dir/.git ]]; then
        echo "The $tap tap is a git repository, so it cannot hold this formula." >&2
        echo "Remove it with 'brew untap $tap', then run this script again." >&2
        exit 1
    fi
    mkdir -p "$tap_dir/Formula"
    install -m 0644 "$dir/openshell.rb" "$tap_dir/Formula/$formula.rb"

    if ! grep -qx "$tap/$formula" <<<"$installed"; then
        brew install --formula "$tap/$formula"
    elif [[ -n ${VERSION:-} ]]; then
        # An upgrade never goes back to an older release, so reinstall.
        brew reinstall --formula "$tap/$formula"
    else
        brew upgrade --formula "$tap/$formula"
    fi
    brew services restart "$tap/$formula"
    register_gateway
)

# The gateway creates its certificates on first start, and registering a local
# gateway needs them. A rerun or an upgrade finds the gateway already
# registered, which the CLI reports as an error, so accept that and leave the
# registration as it is.
register_gateway() {
    local output=
    for _ in {1..30}; do
        if output=$(openshell gateway add https://127.0.0.1:17670 --local --name openshell 2>&1); then
            echo "Registered the local gateway. Check it with: openshell status"
            return 0
        fi
        if grep -q "already exists" <<<"$output"; then
            echo "The local gateway is already registered. Check it with: openshell status"
            return 0
        fi
        sleep 1
    done
    echo "Could not register the gateway: $output" >&2
    echo "Run this once the service is up:" >&2
    echo "  openshell gateway add https://127.0.0.1:17670 --local --name openshell" >&2
    return 1
}

if [[ $(package_manager) == brew ]]; then
    if (( EUID == 0 )); then
        echo "Run this script as your normal user: Homebrew refuses to run as root." >&2
        exit 1
    fi
elif (( EUID != 0 )); then
    echo "Run this script as root." >&2
    exit 1
fi

case "$(package_manager)" in
    brew) install_brew ;;
    apt-get) install_deb ;;
    dnf) install_rpm ;;
    *) echo "No supported package manager found." >&2; exit 1 ;;
esac

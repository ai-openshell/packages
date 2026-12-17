#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0

set -euo pipefail

package_manager() {
    if command -v apt-get >/dev/null; then
        echo apt-get
    elif command -v dnf >/dev/null; then
        echo dnf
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
        printf '%s  %s\n' "${digest#sha256:}" "$file" | sha256sum --check -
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

if (( EUID != 0 )); then
    echo "Run this script as root." >&2
    exit 1
fi

case "$(package_manager)" in
    apt-get) install_deb ;;
    dnf) install_rpm ;;
    *) echo "No supported package manager found." >&2; exit 1 ;;
esac

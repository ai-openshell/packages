#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0

set -euo pipefail

package_manager() {
    if command -v apt-get >/dev/null; then
        echo apt-get
    fi
}

install_deb() {
    repo=ai-openshell/packages
    package="openshell_$(dpkg --print-architecture).deb"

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

    tmp=$(mktemp -d)
    trap 'rm -rf "$tmp"' EXIT
    chmod 755 "$tmp"  # Let apt's _apt user read the package.
    deb=$tmp/$package
    curl -fsSL "https://github.com/$repo/releases/$download/$package" -o "$deb"

    if command -v gh >/dev/null; then
        digest=$(gh api --hostname github.com "repos/$repo/releases/$release" \
            --jq ".assets[] | select(.name == \"$package\") | .digest")
        printf '%s  %s\n' "${digest#sha256:}" "$deb" | sha256sum --check -
    fi

    apt-get install -y "$deb"
}

if (( EUID != 0 )); then
    echo "Run this script as root." >&2
    exit 1
fi

case "$(package_manager)" in
    apt-get) install_deb ;;
    *) echo "No supported package manager found." >&2; exit 1 ;;
esac

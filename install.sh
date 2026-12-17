#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0

set -euo pipefail

if (( EUID != 0 )); then
    echo "Run this script as root." >&2
    exit 1
fi

repo=ai-openshell/packages
if command -v apt-get >/dev/null; then
    manager=apt-get
    package="openshell_$(dpkg --print-architecture).deb"
elif command -v dnf >/dev/null; then
    manager=dnf
    case "$(uname -m)" in
        x86_64) package=openshell_amd64.rpm ;;
        aarch64) package=openshell_arm64.rpm ;;
        *) echo "Unsupported RPM architecture." >&2; exit 1 ;;
    esac
else
    echo "No supported package manager found." >&2
    exit 1
fi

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
if [[ $manager == apt-get ]]; then
    chmod 755 "$tmp"  # Let apt's _apt user read the package.
fi
file=$tmp/$package
curl -fsSL "https://github.com/$repo/releases/$download/$package" -o "$file"

if command -v gh >/dev/null; then
    digest=$(gh api --hostname github.com "repos/$repo/releases/$release" \
        --jq ".assets[] | select(.name == \"$package\") | .digest")
    printf '%s  %s\n' "${digest#sha256:}" "$file" | sha256sum --check -
fi

"$manager" install -y "$file"

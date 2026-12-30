#!/bin/bash
# SPDX-License-Identifier: Apache-2.0
#
# Build the package in a Fedora container, from the source tree mounted at
# /src, and write it to /out. rpmbuild checks the build dependencies but does
# not install them; `dnf builddep` does. The package is also written as
# openshell.rpm, the name the tmachine installer reads.

set -euo pipefail

dnf install -y rpm-build

mkdir /build
cp -r /src /build/openshell
chmod -R u+w /build/openshell
cd /build/openshell
dnf builddep -y --setopt=install_weak_deps=False openshell.spec

# `cargo build` would download the Git and crates.io dependencies itself, but it
# can wait forever on a stalled Git download. Download them here instead, where a
# time limit and retries do not also apply to the compilation.
fetch() {
  local attempts=5
  until timeout 60 cargo fetch --locked --manifest-path "$1/Cargo.toml"; do
    ((--attempts)) || exit 1
    echo "Retrying the $1 crate downloads" >&2
  done
}

fetch desktop
# Build the CLI from the OpenShell commit that Desktop's Cargo.lock pins, which
# Cargo has just checked out.
cp -r ~/.cargo/git/checkouts/openshell-*/*/ openshell
fetch openshell

bash ./cargo-cache.sh rpmbuild -bb --build-in-place openshell.spec
package=(~/rpmbuild/RPMS/*/openshell-*.rpm)
install -m 0644 "${package[@]}" /out/
install -m 0644 "${package[@]}" /out/openshell.rpm
chown "$HOST_OWNER" "/out/${package[0]##*/}" /out/openshell.rpm

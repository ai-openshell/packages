#!/bin/bash
# SPDX-License-Identifier: Apache-2.0
#
# Build the package in a Debian container, from the source tree mounted at
# /src, and write it to /out. dpkg-buildpackage checks the build dependencies
# but does not install them; `apt-get build-dep` does. Rust comes from
# backports: Debian 13's own is older than OpenShell needs. The package is
# also written as openshell.deb, the name the tmachine installer reads.

set -euo pipefail

export DEBIAN_FRONTEND=noninteractive
echo 'deb http://deb.debian.org/debian trixie-backports main' \
  >/etc/apt/sources.list.d/backports.list
apt-get update

mkdir /build
cp -r /src /build/openshell
chmod -R u+w /build/openshell
cd /build/openshell
apt-get install -y --no-install-recommends rustc/trixie-backports cargo/trixie-backports
apt-get build-dep -y --no-install-recommends ./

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

bash ./cargo-cache.sh dpkg-buildpackage --build=binary --no-sign
install -m 0644 ../openshell_*.deb /out/
install -m 0644 ../openshell_*.deb /out/openshell.deb
chown "$HOST_OWNER" /out/*.deb

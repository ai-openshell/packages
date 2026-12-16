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

dpkg-buildpackage --build=binary --no-sign
install -m 0644 ../openshell_*.deb /out/
install -m 0644 ../openshell_*.deb /out/openshell.deb
chown "$HOST_OWNER" /out/*.deb

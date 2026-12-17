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

rpmbuild -bb --build-in-place openshell.spec
package=(~/rpmbuild/RPMS/*/openshell-*.rpm)
install -m 0644 "${package[@]}" /out/
install -m 0644 "${package[@]}" /out/openshell.rpm
chown "$HOST_OWNER" "/out/${package[0]##*/}" /out/openshell.rpm

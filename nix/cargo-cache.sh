#!/bin/bash
# SPDX-License-Identifier: Apache-2.0
#
# Only CI mounts a compiled dependency cache. Keep final binaries in the
# container's normal target directory for the package installers.
set -euo pipefail

if [[ ! -d /cargo-cache ]]; then
  exec "$@"
fi

export CARGO_BUILD_BUILD_DIR=/cargo-cache/build
trap 'chown -R "$HOST_OWNER" /cargo-cache' EXIT

# The distro repositories can update rustc and native libraries independently
# of the pinned container image. Discard incompatible build intermediates.
if command -v dpkg-query >/dev/null; then
  dpkg-query -W > /tmp/toolchain
else
  rpm -qa --qf '%{NAME} %{EPOCHNUM}:%{VERSION}-%{RELEASE}.%{ARCH}\n' | sort > /tmp/toolchain
fi
if [[ ! -f /cargo-cache/toolchain || $(</tmp/toolchain) != "$(</cargo-cache/toolchain)" ]]; then
  echo "No matching toolchain cache, building dependencies from scratch"
  rm -rf /cargo-cache/build
  cp /tmp/toolchain /cargo-cache/toolchain
fi

"$@"

# Remove the first-party crates from both workspaces before saving the cache.
for workspace in desktop openshell; do
  cargo clean --frozen --release --workspace --target-dir "$PWD/target" \
    --manifest-path "$workspace/Cargo.toml"
done

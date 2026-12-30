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

"$@"

# Remove the first-party crates from both workspaces before saving the cache.
for workspace in desktop openshell; do
  cargo clean --frozen --release --workspace --target-dir "$PWD/target" \
    --manifest-path "$workspace/Cargo.toml"
done

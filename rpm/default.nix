# SPDX-License-Identifier: Apache-2.0
#
# Builds the package in a Fedora container and writes it to a directory,
# `artifacts` unless one is given: `nix run .#rpm -- <directory>`. This needs
# Docker.
{
  callPackage,
  desktop,
  runtimeArtifacts,
  versions,
  writeShellApplication,
}:
let
  project = callPackage ./project.nix {
    inherit desktop runtimeArtifacts;
    desktopVersion = versions.desktop;
  };
  image = "docker.io/library/fedora:44@sha256:15da97ed9aa94dd3d92c3925eb89520f6c80e07ea7ee24cba848d1f8b6912b3e";
in
writeShellApplication {
  name = "build-rpm";
  runtimeEnv.OPENSHELL_GIT_VERSION = versions.openshell;
  text = ''
    output=$(mkdir -p "''${1:-artifacts}" && cd "''${1:-artifacts}" && pwd)
    # The runner's Docker daemon shares the workspace but cannot see the Nix store.
    src=$(mktemp -d "$PWD/.rpm-src.XXXXXXXX")
    trap 'rm -rf -- "$src"' EXIT
    cp -r ${project}/. "$src/"
    chmod -R u+w "$src"

    if [[ "''${OPENSHELL_CARGO_CACHE:-}" == 1 ]]; then
      mkdir -p "$output/cargo-target/crates"
      cache=(
        --volume "$output/cargo-target:/cargo-cache"
        --volume "$output/cargo-target/crates:/root/.cargo/registry/cache"
      )
    else
      cache=(--volume openshell-rpm-cargo:/root/.cargo/registry)
    fi

    docker run --rm \
      --volume "$src:/src:ro" \
      --volume "$output:/out" \
      "''${cache[@]}" \
      --env HOST_OWNER="$(id -u):$(id -g)" \
      --env OPENSHELL_GIT_VERSION \
      ${image} /src/build.sh

    ls -l "$output"
  '';
}

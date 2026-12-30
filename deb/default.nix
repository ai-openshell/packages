# SPDX-License-Identifier: Apache-2.0
#
# Builds the package in a Debian container and writes it to a directory,
# `artifacts` unless one is given: `nix run .#deb -- <directory>`. This needs
# Docker.
{
  callPackage,
  desktop,
  lib,
  runtimeArtifacts,
  versions,
  writeShellApplication,
}:
let
  project = callPackage ./project.nix {
    inherit desktop runtimeArtifacts;
    desktopVersion = versions.desktop;
  };
  image = "docker.io/library/debian:13@sha256:3cda3ca472ce45507a5109c6a3907093e24d9ae67d55954c9a07a45665dafba2";
in
writeShellApplication {
  name = "build-deb";
  passthru.release = {
    version = versions.desktop;
    channel =
      if lib.hasInfix "-" versions.desktop then
        "prereleases"
      else if builtins.match "[0-9]+[.][0-9]+[.][0-9]+" versions.desktop != null then
        "release"
      else
        throw "Unexpected Desktop version ${versions.desktop}";
  };
  runtimeEnv.OPENSHELL_GIT_VERSION = versions.openshell;
  text = ''
    output=$(mkdir -p "''${1:-artifacts}" && cd "''${1:-artifacts}" && pwd)
    # The runner's Docker daemon shares the workspace but cannot see the Nix store.
    src=$(mktemp -d "$PWD/.deb-src.XXXXXXXX")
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
      cache=(--volume openshell-deb-cargo:/root/.cargo/registry)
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

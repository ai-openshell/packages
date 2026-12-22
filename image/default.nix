# SPDX-License-Identifier: Apache-2.0
#
# Builds the gateway image for the host's architecture and loads it into the
# local Docker daemon: `nix run .#image -- [tag]`. The tag is
# `quay.io/ai-openshell/openshelld:<Desktop version>` unless one is given.
{
  callPackage,
  desktop,
  runtimeArtifacts,
  versions,
  writeShellApplication,
}:
let
  project = callPackage ./project.nix { inherit desktop runtimeArtifacts; };
in
writeShellApplication {
  name = "build-image";
  runtimeEnv.OPENSHELL_GIT_VERSION = versions.openshell;
  text = ''
    tag=''${1:-quay.io/ai-openshell/openshelld:${versions.desktop}}
    # The runner's Docker daemon shares the workspace but cannot see the Nix store.
    src=$(mktemp -d "$PWD/.image-src.XXXXXXXX")
    trap 'rm -rf -- "$src"' EXIT
    cp -r ${project}/. "$src/"
    chmod -R u+w "$src"

    docker build --tag "$tag" \
      --build-arg OPENSHELL_GIT_VERSION="$OPENSHELL_GIT_VERSION" \
      "$src"
    echo "Built $tag"
  '';
}

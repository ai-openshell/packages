# SPDX-License-Identifier: Apache-2.0
{
  description = "Packages for OpenShell";

  inputs = {
    openshell = {
      url = "github:ai-openshell/openshell/v0.1.11";
      flake = false;
    };
    desktop = {
      url = "github:ai-openshell/desktop/bda286f02c74e9e66c46e0285d96d3fc61454969";
      flake = false;
    };
  };

  outputs =
    { openshell, desktop, ... }:
    let
      sources = { inherit openshell desktop; };
      lock = builtins.fromJSON (builtins.readFile ./flake.lock);
    in
    {
      inherit sources;
      metadata = builtins.mapAttrs (import ./nix/metadata.nix { inherit lock; }) sources;
    };
}

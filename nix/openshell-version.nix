# SPDX-License-Identifier: Apache-2.0

{ inputs, ... }:
{
  flake.lib.openshellVersion =
    let
      lock = builtins.fromJSON (builtins.readFile "${inputs.desktop}/flake.lock");
    in
    inputs.nixpkgs.lib.removePrefix "v" lock.nodes.openshell.original.ref;
}

# SPDX-License-Identifier: Apache-2.0
{ inputs, ... }:
let
  lock = builtins.fromJSON (builtins.readFile ../flake.lock);
in
{
  perSystem =
    { pkgs, lib, ... }:
    {
      packages.snap-project = pkgs.callPackage ./. {
        inherit (inputs) openshell desktop;
        version = lib.removePrefix "v" lock.nodes.openshell.original.ref;
      };
    };
}

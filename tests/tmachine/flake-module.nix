# SPDX-License-Identifier: Apache-2.0

{ inputs, ... }:
{
  perSystem =
    { pkgs, ... }:
    {
      packages.tmachine = pkgs.callPackage ./. { inherit (inputs) desktop openshell; };
    };
}

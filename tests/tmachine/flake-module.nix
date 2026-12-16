# SPDX-License-Identifier: Apache-2.0

{ inputs, ... }:
{
  perSystem =
    { pkgs, ... }:
    {
      packages = pkgs.lib.optionalAttrs pkgs.stdenv.hostPlatform.isLinux {
        tmachine = pkgs.callPackage ./. { inherit (inputs) desktop openshell; };
      };
    };
}

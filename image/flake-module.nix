# SPDX-License-Identifier: Apache-2.0

{ inputs, versions, ... }:
{
  perSystem =
    { pkgs, self', ... }:
    {
      packages = pkgs.lib.optionalAttrs pkgs.stdenv.hostPlatform.isLinux {
        image = pkgs.callPackage ./. {
          inherit (inputs) desktop;
          inherit versions;
          runtimeArtifacts = self'.packages.openshell-runtime-artifacts;
        };
      };
    };
}

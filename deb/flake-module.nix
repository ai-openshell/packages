# SPDX-License-Identifier: Apache-2.0

{ inputs, ... }:
{
  perSystem =
    { pkgs, self', ... }:
    {
      packages.deb = pkgs.callPackage ./. {
        inherit (inputs) desktop;
        inherit (inputs.self.lib) openshellVersion;
        inherit (self'.packages) vm-runtime;
      };
    };
}

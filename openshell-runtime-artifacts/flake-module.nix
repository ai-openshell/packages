# SPDX-License-Identifier: Apache-2.0

{
  inputs,
  lib,
  versions,
  ...
}:
{
  perSystem =
    {
      config,
      pkgs,
      system,
      ...
    }:
    let
      inherit (pkgs.stdenv.hostPlatform) isLinux;
      # The guest is Linux. On Apple silicon it is aarch64, cross-built from macOS.
      guestSystem = if isLinux then system else "aarch64-linux";
      guestPkgs = if isLinux then pkgs else pkgs.pkgsCross.aarch64-multiplatform;
      kernel = inputs.sandbox-kernels.packages.${guestSystem}.linux-lts;
      openshellRev = inputs.openshell.rev;
      openshellVersion = versions.openshell;
    in
    {
      packages = {
        update = config.packages.update-runtime-artifacts;
        update-runtime-artifacts = pkgs.writeShellScriptBin "update-runtime-artifacts" ''
          root=$(git rev-parse --show-toplevel) || exit 1
          exec ${pkgs.python3}/bin/python3 ${./update.py} \
            ${openshellRev} ${lib.escapeShellArg openshellVersion} ${kernel.version} \
            "$root/openshell-runtime-artifacts/pins.json"
        '';
      }
      // {
        openshell-runtime-artifacts = pkgs.callPackage ./. {
          inherit kernel openshellRev openshellVersion;
          inherit guestSystem;
          umoci = guestPkgs.pkgsStatic.umoci;
        };
      };
    };
}

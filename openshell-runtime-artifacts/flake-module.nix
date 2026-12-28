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
      # The updater only needs the shared Linux kernel version on macOS.
      kernelSystem = if isLinux then system else "x86_64-linux";
      kernel = inputs.sandbox-kernels.packages.${kernelSystem}.linux-lts;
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
      // lib.optionalAttrs isLinux {
        openshell-runtime-artifacts = pkgs.callPackage ./. {
          inherit kernel openshellRev openshellVersion;
        };
      };
    };
}

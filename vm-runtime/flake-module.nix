# SPDX-License-Identifier: Apache-2.0

{ inputs, versions, ... }:
{
  perSystem =
    { pkgs, system, ... }:
    let
      kernel = inputs.desktop.packages.${system}.vm-kernel;
      openshellRev = inputs.openshell.rev;
      openshellVersion = versions.openshell;
    in
    {
      packages.vm-runtime = pkgs.callPackage ./. {
        inherit kernel openshellRev openshellVersion;
      };
      packages.update-vm-runtime = pkgs.writeShellScriptBin "update-vm-runtime" ''
        exec ${pkgs.python3}/bin/python3 ${./update.py} \
          ${openshellRev} ${openshellVersion} ${kernel.version}
      '';
    };
}

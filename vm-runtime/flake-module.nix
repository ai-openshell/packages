# SPDX-License-Identifier: Apache-2.0

{ inputs, ... }:
{
  perSystem =
    { pkgs, system, ... }:
    {
      packages.vm-runtime = pkgs.callPackage ./. { inherit (inputs) desktop; };
      packages.update-vm-runtime = pkgs.writeShellScriptBin "update-vm-runtime" ''
        exec ${pkgs.python3}/bin/python3 ${./update.py} \
          ${inputs.openshell.rev} ${inputs.desktop.packages.${system}.vm-kernel.version}
      '';
    };
}

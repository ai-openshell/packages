# SPDX-License-Identifier: Apache-2.0
{
  ansible,
  desktop,
  formats,
  openshell,
  qemu,
  sshpass,
  stdenv,
  writeShellApplication,
  writeText,
}:
let
  inherit (stdenv.hostPlatform) system;
  images = import "${openshell}/tests/tmachine/images.nix" {
    pkgs = openshell.inputs.nixpkgs.legacyPackages.${system};
  };
  config = (formats.yaml { }).generate "tmachine-config.yaml" (
    import ./config.nix {
      inherit images;
      kernelVersion = writeText "vm-kernel-version" desktop.packages.${system}.vm-kernel.version;
    }
  );
in
writeShellApplication {
  name = "tmachine";
  runtimeInputs = [
    (qemu.override { hostCpuOnly = true; })
    ansible
    sshpass
  ];
  runtimeEnv.ANSIBLE_CONFIG = "${./ansible}/ansible.cfg";
  text = ''
    exec ${openshell.packages.${system}.tmachine-unwrapped}/bin/tmachine --config ${config} "$@"
  '';
}

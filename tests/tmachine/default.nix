# SPDX-License-Identifier: Apache-2.0
#
# OpenShell's tmachine, with the machines and playbooks of this repository.
{
  ansible,
  formats,
  openshell,
  qemu,
  sshpass,
  stdenv,
  writeShellApplication,
}:
let
  inherit (stdenv.hostPlatform) system;
  images = import "${openshell}/tests/tmachine/images.nix" {
    pkgs = openshell.inputs.nixpkgs.legacyPackages.${system};
  };
  config = (formats.yaml { }).generate "tmachine-config.yaml" (
    import ./config.nix { ubuntuImage = images.ubuntu; }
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

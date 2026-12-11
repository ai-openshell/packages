# SPDX-License-Identifier: Apache-2.0
{
  ansible,
  fetchurl,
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
  # The deb holds only openshelld, so the tests drive it with a released CLI.
  cliArchive = fetchurl (
    {
      x86_64-linux = {
        url = "https://github.com/ai-openshell/openshell/releases/download/v0.1.12/openshell-x86_64-unknown-linux-musl.tar.gz";
        sha256 = "c7a405a031cd2900d04a6489980a01653b6adac003b821dba0d5cc0e46240b5d";
      };
      aarch64-linux = {
        url = "https://github.com/ai-openshell/openshell/releases/download/v0.1.12/openshell-aarch64-unknown-linux-musl.tar.gz";
        sha256 = "8eb74835466f39ca82d053462441680704b858410eacc42a9d5d9b735ea9f6bd";
      };
    }
    .${system}
  );
  config = (formats.yaml { }).generate "tmachine-config.yaml" (
    import ./config.nix { inherit images cliArchive; }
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

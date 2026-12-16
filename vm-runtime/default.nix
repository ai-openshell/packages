# SPDX-License-Identifier: Apache-2.0
{
  desktop,
  fetchurl,
  lib,
  pkgsStatic,
  runCommand,
  stdenv,
  zstd,
}:
let
  inherit (stdenv.hostPlatform) system;
  kernel = desktop.packages.${system}.vm-kernel;
  pins = lib.importJSON ./pins.json;
  layers = lib.mapAttrs (
    image: sha256:
    fetchurl {
      url = "https://quay.io/v2/ai-openshell/${image}/blobs/sha256:${sha256}";
      inherit sha256;
    }
  ) pins.layers.${system};
in
assert lib.assertMsg (
  pins.openshellRev == desktop.inputs.openshell.rev && pins.kernelVersion == kernel.version
) "Run nix run .#update-vm-runtime to refresh the Quay layers for Desktop";
runCommand "openshell-vm-runtime" { nativeBuildInputs = [ zstd ]; } ''
  set -o pipefail
  mkdir $out
  tar -xOzf ${layers.sandbox-kernel} ./${kernel.target} >$out/vm-kernel
  tar -xOzf ${layers.sandbox} openshell-sandbox | zstd -q >$out/openshell-sandbox.zst
  tar -xOzf ${layers.supervisor} openshell-supervisor | zstd -q >$out/openshell-supervisor.zst
  zstd -qc ${pkgsStatic.umoci}/bin/umoci >$out/umoci.zst
''

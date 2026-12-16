# SPDX-License-Identifier: Apache-2.0
{
  fetchurl,
  kernel,
  lib,
  openshellRev,
  openshellVersion,
  pkgsStatic,
  runCommand,
  stdenv,
  zstd,
}:
let
  inherit (stdenv.hostPlatform) system;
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
  pins.openshellRev == openshellRev
  && pins.openshellVersion == openshellVersion
  && pins.kernelVersion == kernel.version
) "Run nix run .#update-vm-runtime to refresh the Quay layers for Desktop";
runCommand "openshell-vm-runtime" { nativeBuildInputs = [ zstd ]; } ''
  set -o pipefail
  mkdir $out
  tar -xOzf ${layers.sandbox-kernel} ./${kernel.target} >$out/vm-kernel
  tar -xzf ${layers.sandbox} -C "$out" openshell-sandbox
  tar -xOzf ${layers.supervisor} openshell-supervisor | zstd -q >$out/openshell-supervisor.zst
  zstd -qc ${pkgsStatic.umoci}/bin/umoci >$out/umoci.zst
''

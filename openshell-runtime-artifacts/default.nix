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
) "Run nix run .#update-runtime-artifacts to refresh the Quay layers for Desktop";
# Keep the static guest binary aligned with Desktop's openshell-driver-vm/runtime/pins.env.
assert lib.assertMsg (
  pkgsStatic.umoci.version == "0.6.0"
) "Check Desktop's umoci pin before updating";
runCommand "openshell-runtime-artifacts"
  {
    outputs = [
      "out"
      "embed"
    ];
    nativeBuildInputs = [ zstd ];
  }
  ''
    set -o pipefail
    mkdir $out $embed
    tar -xOzf ${layers.sandbox-kernel} ./${kernel.target} >$out/vm-kernel
    tar -xzf ${layers.sandbox} -C "$out" openshell-sandbox
    tar -xOzf ${layers.supervisor} openshell-supervisor | zstd -q >$embed/openshell-supervisor.zst
    zstd -qc ${pkgsStatic.umoci}/bin/umoci >$embed/umoci.zst
  ''

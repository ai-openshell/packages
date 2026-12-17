# SPDX-License-Identifier: Apache-2.0
{
  fetchurl,
  guestSystem ? stdenv.hostPlatform.system,
  kernel,
  lib,
  openshellRev,
  openshellVersion,
  runCommand,
  stdenv,
  # A static build for the guest, which on macOS is a different system from the host.
  umoci,
  zstd,
}:
let
  pins = lib.importJSON ./pins.json;
  layers = lib.mapAttrs (
    image: sha256:
    fetchurl {
      url = "https://quay.io/v2/ai-openshell/${image}/blobs/sha256:${sha256}";
      inherit sha256;
    }
  ) pins.layers.${guestSystem};
in
assert lib.assertMsg (
  pins.openshellRev == openshellRev
  && pins.openshellVersion == openshellVersion
  && pins.kernelVersion == kernel.version
) "Run nix run .#update-runtime-artifacts to refresh the Quay layers for Desktop";
# Keep the static guest binary aligned with Desktop's openshell-driver-vm/runtime/pins.env.
assert lib.assertMsg (umoci.version == "0.6.0") "Check Desktop's umoci pin before updating";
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
    zstd -qc ${umoci}/bin/umoci >$embed/umoci.zst
  ''

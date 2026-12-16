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
  # The supervisor executable is in the last layer of its distroless image.
  digests = {
    x86_64-linux = {
      sandbox-kernel = "5616ff4405d0754ed4d68b443589fa9b080a8da9c5823b3ab0ad86d72917699a";
      sandbox = "937f69c187bf85ccfba4ec9e4a57cdbc297479986a02e06ccf4838f4b3b62f0d";
      supervisor = "898e4f7c27baec2b065577d0058b7a9aeed60afa0cfdf8025550bebf84c565d7";
    };
    aarch64-linux = {
      sandbox-kernel = "1b7b97847d71fa54528cb4ae7886425142b52f681f0e4544d5f0e82033ad0f49";
      sandbox = "703bbb205d7e9b524970b3b7c4f1677140f80cad4b8e49d617142f28d027bb92";
      supervisor = "67a0785cf83efb1713759ca8a1937ab77b3b8159e89781d9e8e72bcf02382c34";
    };
  };
  layers = lib.mapAttrs (
    image: sha256:
    fetchurl {
      url = "https://quay.io/v2/ai-openshell/${image}/blobs/sha256:${sha256}";
      inherit sha256;
    }
  ) digests.${system};
in
assert lib.assertMsg (
  desktop.inputs.openshell.rev == "a1efbb3839b857683b4602704b532e02757537a5"
) "Refresh the sandbox and supervisor layers for the pinned OpenShell revision";
assert lib.assertMsg (
  kernel.version == "6.18.67"
) "Refresh the sandbox-kernel layers for the pinned kernel";
runCommand "openshell-vm-runtime" { nativeBuildInputs = [ zstd ]; } ''
  set -o pipefail
  mkdir $out
  tar -xOzf ${layers.sandbox-kernel} ./${kernel.target} >$out/vm-kernel
  tar -xOzf ${layers.sandbox} openshell-sandbox | zstd -q >$out/openshell-sandbox.zst
  tar -xOzf ${layers.supervisor} openshell-supervisor | zstd -q >$out/openshell-supervisor.zst
  zstd -qc ${pkgsStatic.umoci}/bin/umoci >$out/umoci.zst
''

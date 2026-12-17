# SPDX-License-Identifier: Apache-2.0

{ inputs, versions, ... }:
{
  perSystem =
    { pkgs, self', ... }:
    let
      rust = inputs.desktop.inputs.rust-overlay.lib.mkRustBin { } pkgs;
      toolchain = rust.fromRustupToolchainFile "${inputs.desktop}/rust-toolchain.toml";
      rustPlatform = pkgs.makeRustPlatform {
        cargo = toolchain;
        rustc = toolchain;
      };
    in
    {
      packages = pkgs.lib.optionalAttrs pkgs.stdenv.hostPlatform.isDarwin rec {
        openshelld = pkgs.callPackage ./openshelld.nix {
          inherit rustPlatform;
          src = inputs.desktop;
          openshell = inputs.openshell;
          openshellVersion = versions.openshell;
          runtimeArtifacts = self'.packages.openshell-runtime-artifacts;
        };
        macos = pkgs.callPackage ./tarball.nix {
          inherit openshelld;
          runtimeArtifacts = self'.packages.openshell-runtime-artifacts;
          version = versions.desktop;
        };
      };
    };
}

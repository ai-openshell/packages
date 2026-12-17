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
      z3Static = pkgs.callPackage ./z3-static.nix { };
    in
    {
      packages = pkgs.lib.optionalAttrs pkgs.stdenv.hostPlatform.isDarwin rec {
        openshell = pkgs.callPackage ./openshell.nix {
          inherit rustPlatform;
          src = inputs.openshell;
          openshellVersion = versions.openshell;
        };
        openshell-prover = pkgs.callPackage ./openshell.nix {
          inherit rustPlatform;
          src = inputs.openshell;
          openshellVersion = versions.openshell;
          cargoPackage = "openshell-prover-cli";
          binName = "openshell-prover";
          z3 = z3Static;
        };
        openshelld = pkgs.callPackage ./openshelld.nix {
          inherit rustPlatform;
          z3 = z3Static;
          src = inputs.desktop;
          openshell = inputs.openshell;
          openshellVersion = versions.openshell;
          runtimeArtifacts = self'.packages.openshell-runtime-artifacts;
        };
        macos = pkgs.callPackage ./tarball.nix {
          inherit openshell openshell-prover openshelld;
          entitlements = "${inputs.desktop}/crates/openshell-driver-vm/entitlements.plist";
          runtimeArtifacts = self'.packages.openshell-runtime-artifacts;
          version = versions.desktop;
        };
        macos-formula = pkgs.callPackage ./formula.nix {
          tarball = macos;
          version = versions.desktop;
        };
      };
    };
}

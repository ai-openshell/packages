# SPDX-License-Identifier: Apache-2.0
{
  description = "Packages for OpenShell";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    treefmt-nix = {
      url = "github:numtide/treefmt-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    openshell = {
      url = "github:ai-openshell/openshell/v0.1.11";
      flake = false;
    };
    desktop = {
      url = "github:ai-openshell/desktop/bda286f02c74e9e66c46e0285d96d3fc61454969";
      flake = false;
    };
  };

  outputs =
    {
      self,
      nixpkgs,
      treefmt-nix,
      openshell,
      desktop,
    }:
    let
      systems = [
        "x86_64-linux"
        "aarch64-linux"
      ];
      forEachSystem = f: nixpkgs.lib.genAttrs systems (system: f nixpkgs.legacyPackages.${system});
      treefmt = pkgs: treefmt-nix.lib.evalModule pkgs ./treefmt.nix;
      sources = { inherit openshell desktop; };
      lock = builtins.fromJSON (builtins.readFile ./flake.lock);
    in
    {
      inherit sources;
      formatter = forEachSystem (pkgs: (treefmt pkgs).config.build.wrapper);
      checks = forEachSystem (pkgs: {
        formatting = (treefmt pkgs).config.build.check self;
      });
      metadata = builtins.mapAttrs (import ./nix/metadata.nix { inherit lock; }) sources;
    };
}

# SPDX-License-Identifier: Apache-2.0
{
  description = "Packages for OpenShell";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    flake-parts = {
      url = "github:hercules-ci/flake-parts";
      inputs.nixpkgs-lib.follows = "nixpkgs";
    };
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
    inputs@{ flake-parts, ... }:
    flake-parts.lib.mkFlake { inherit inputs; } {
      imports = [ inputs.treefmt-nix.flakeModule ];

      systems = [
        "x86_64-linux"
        "aarch64-linux"
      ];

      perSystem.treefmt = {
        projectRootFile = "flake.nix";
        programs.nixfmt.enable = true;
      };

      flake = rec {
        sources = { inherit (inputs) openshell desktop; };
        metadata = builtins.mapAttrs (_: source: {
          rev = source.rev or null;
          inherit (source) narHash;
        }) sources;
      };
    };
}

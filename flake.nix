# SPDX-License-Identifier: Apache-2.0
{
  description = "Packages for OpenShell";

  nixConfig = {
    extra-substituters = [ "https://openshell.cachix.org" ];
    extra-trusted-public-keys = [
      "openshell.cachix.org-1:OAr5MunsfH5PZvUsfD08OtGx5RtcwdNZGJdU5FqLm5w="
    ];
  };

  inputs = {
    nixpkgs.follows = "openshell/nixpkgs";
    flake-parts = {
      url = "github:hercules-ci/flake-parts";
      inputs.nixpkgs-lib.follows = "nixpkgs";
    };
    treefmt-nix = {
      url = "github:numtide/treefmt-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    desktop = {
      url = "github:ai-openshell/desktop/v0.1.15-pre.5";
      inputs.flake-parts.follows = "flake-parts";
      inputs.treefmt-nix.follows = "treefmt-nix";
    };
    openshell.follows = "desktop/openshell";
    sandbox-kernels.follows = "desktop/sandbox-kernels";
  };

  outputs =
    inputs@{ flake-parts, ... }:
    flake-parts.lib.mkFlake { inherit inputs; } {
      systems = [
        "x86_64-linux"
        "aarch64-linux"
        "aarch64-darwin"
      ];

      perSystem =
        { pkgs, ... }:
        {
          devShells.default = pkgs.mkShellNoCC {
            packages = [
              pkgs.gh
              pkgs.nodejs_24
            ];
          };
        };

      imports = [
        ./nix/formatter.nix
        ./nix/versions.nix
        ./openshell-runtime-artifacts/flake-module.nix
        ./deb/flake-module.nix
        ./rpm/flake-module.nix
        ./image/flake-module.nix
        ./tests/tmachine/flake-module.nix
      ];
    };
}

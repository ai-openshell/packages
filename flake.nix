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
    openshell.url = "github:ai-openshell/openshell/v0.1.12-pre.5";
    desktop = {
      url = "github:ai-openshell/desktop/d3ae604afd47ba2e37df6d83847316c64531c241";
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

      perSystem =
        { pkgs, ... }:
        {
          treefmt = {
            projectRootFile = "flake.nix";
            programs.nixfmt.enable = true;
            programs.yamlfmt = {
              enable = true;
              settings.formatter.retain_line_breaks_single = true;
            };
          };

          packages.deb = pkgs.callPackage ./deb { inherit (inputs) desktop; };
          packages.tmachine = pkgs.callPackage ./tests/tmachine { inherit (inputs) openshell; };
        };
    };
}

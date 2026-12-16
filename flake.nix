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
    desktop.url = "github:ai-openshell/desktop/f006ddad4739fd29d4b38dcab8affbae60af554d";
    openshell.follows = "desktop/openshell";
  };

  outputs =
    inputs@{ flake-parts, ... }:
    flake-parts.lib.mkFlake { inherit inputs; } {
      imports = [ inputs.treefmt-nix.flakeModule ];

      flake.lib.openshellVersion =
        let
          lock = builtins.fromJSON (builtins.readFile "${inputs.desktop}/flake.lock");
        in
        inputs.nixpkgs.lib.removePrefix "v" lock.nodes.openshell.original.ref;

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

          packages.deb = pkgs.callPackage ./deb {
            inherit (inputs) desktop;
            inherit (inputs.self.lib) openshellVersion;
          };
          packages.tmachine = pkgs.callPackage ./tests/tmachine { inherit (inputs) desktop openshell; };
        };
    };
}

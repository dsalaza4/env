{
  description = "My MacOS environment";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixpkgs-unstable";
    nix-darwin = {
      url = "github:nix-darwin/nix-darwin/master";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    home-manager = {
      url = "github:nix-community/home-manager/master";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    flake-parts = {
      url = "github:hercules-ci/flake-parts";
      inputs.nixpkgs-lib.follows = "nixpkgs";
    };
  };

  outputs =
    inputs@{ flake-parts, ... }:
    flake-parts.lib.mkFlake { inherit inputs; } (
      let
        modules = import ./modules;
      in
      {
        systems = [
          "aarch64-darwin"
          "x86_64-linux" # CI checks
        ];

        perSystem = { pkgs, system, ... }: {
          packages = pkgs.lib.optionalAttrs pkgs.stdenv.hostPlatform.isDarwin {
            inherit (inputs.nix-darwin.packages.${system}) darwin-rebuild;
          };

          checks = {
            statix = pkgs.runCommand "statix" { buildInputs = [ pkgs.statix ]; } ''
              statix check ${./.}
              touch $out
            '';
            nixfmt-tree = pkgs.runCommand "nixfmt-tree" { buildInputs = [ pkgs.nixfmt-tree ]; } ''
              treefmt --fail-on-change --no-cache --walk filesystem --tree-root ${./.}
              touch $out
            '';
          };
        };

        flake = {
          inherit (modules) home-manager darwin;

          darwinConfigurations = import ./machines { inherit inputs modules; };
        };
      }
    );
}

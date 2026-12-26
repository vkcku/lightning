{
  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs/nixpkgs-unstable";
    treefmt-nix = {
      url = "github:numtide/treefmt-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs =
    { nixpkgs, treefmt-nix, ... }:
    let
      system = "x86_64-linux";
      pkgs = nixpkgs.legacyPackages."${system}";
      treefmt = treefmt-nix.lib.mkWrapper pkgs {
        programs = {
          # keep-sorted start
          keep-sorted.enable = true;
          nixfmt.enable = true;
          shellcheck.enable = true;
          shfmt.enable = true;
          zig.enable = true;
          # keep-sorted end
        };

        settings.formatter."markdown" =
          let
            conf = (pkgs.formats.toml { }).generate "rumdl.toml" {
              global = {
                enable = [ "ALL" ];
                flavor = "gfm";
              };

              MD013 = {
                code-blocks = false;
                line-length = 80;
                reflow = true;
                reflow-mode = "normalize";
                stern = true;
              };
            };
          in
          {
            command = "${pkgs.rumdl}/bin/rumdl";
            options = [
              "--config"
              "${conf}"
              "check"
              "--fix"
            ];
            includes = [ "*.md" ];
          };
      };

    in
    {
      packages."${system}" = rec {
        default = lightning;

        lightning = pkgs.callPackage ./pkgs/lightning.nix { };
      };

      devShells."${system}".default =
        let
          maiaWeights = pkgs.callPackage ./pkgs/maia-weights.nix { };

          openingBook = pkgs.callPackage ./pkgs/opening-book.nix { };
        in
        pkgs.mkShellNoCC {
          name = "lightning";

          packages = [
            # keep-sorted start
            pkgs.fastchess
            pkgs.lc0
            pkgs.stockfish
            pkgs.zig
            pkgs.zls
            treefmt
            # keep-sorted end
          ];

          shellHook = ''
            rm -rf tournaments
            mkdir tournaments
            ln -s "${maiaWeights}" tournaments/model-weights
            ln -s "${openingBook}/8moves_v3.pgn" tournaments/opening-book.pgn
          '';
        };
    };
}

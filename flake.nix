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
      systems = [
        # keep-sorted start
        "aarch64-darwin"
        "aarch64-linux"
        "x86_64-linux"
        # keep-sorted end
      ];

      eachSystem =
        f:
        nixpkgs.lib.genAttrs systems (
          system:
          f {
            inherit system;
            pkgs = nixpkgs.legacyPackages."${system}";
          }
        );

    in
    {
      packages = eachSystem (
        { pkgs, ... }:
        let
          lightning = pkgs.callPackage ./pkgs/lightning.nix { };
        in
        {
          inherit lightning;
          default = lightning;
        }
      );

      devShells = eachSystem (
        { pkgs, ... }:
        let
          maiaWeights = pkgs.callPackage ./pkgs/maia-weights.nix { };
          openingBook = pkgs.callPackage ./pkgs/opening-book.nix { };
          treefmt = pkgs.callPackage ./pkgs/treefmt.nix { inherit treefmt-nix; };
        in
        {
          default = pkgs.mkShellNoCC {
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
        }
      );
    };
}

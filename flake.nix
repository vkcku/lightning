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

      maiaWeights =
        let
          maiaRev = "749204cf5979ce7f8b0412e804a4ee7c83c49ff8";
        in
        pkgs.linkFarm "maia-weights" (
          nixpkgs.lib.mapAttrsToList
            (weight: hash: {
              name = "maia-${weight}.pb.gz";
              path = pkgs.fetchurl {
                inherit hash;
                url = "https://github.com/CSSLab/maia-chess/raw/${maiaRev}/maia_weights/maia-${weight}.pb.gz";
              };
            })
            {
              "1100" = "sha256-4c8c0Mlrik+monX0uf1U7R/+v5/kRkG5/O3tMQ6WGcQ=";
              "1200" = "sha256-6tS6lT8jOucymZ68HitnU3gUhSfrz60vCsvF5MIk2Y4=";
              "1300" = "sha256-Nhlfh79HYYNLqgv4dHKxhQmnJhqdfW8ahEMmE2mnM/I=";
              "1400" = "sha256-1TU+pnZjVtrS0okgxmkvN6XzCWN2fxoxBdM7TQrwEeg=";
              "1500" = "sha256-NatvIEIdWeHfOxfFpQFpR69MZ2E2jvhARKmpx2GamgA=";
              "1600" = "sha256-0snllIWBrPS5/AsecgxdwP5kzoDPxKI50/ikLhF2yHY=";
              "1700" = "sha256-0nfqzXktNAowq7Rk3GUSclTmXKxXq8oX+sxGmIm5ZHg=";
              "1800" = "sha256-ADGtfEJWsf0J++vShBjWRNaLJs0qRd9JZ8z1x+ycSWU=";
              "1900" = "sha256-4vVl9C182fEiVX5txOuE5buu3O2h1ATcSF02EcfJehI=";
            }
        );

      openingBook =
        let
          rev = "37751b08db745aa02babfa74056dd1168b9da803";
        in
        pkgs.fetchzip {
          hash = "sha256-wRkFYhWDqGVwCFpk63OkxQ/byyW6qrmPLP62ctwrefc=";
          url = "https://github.com/official-stockfish/books/raw/${rev}/8moves_v3.pgn.zip";
        };
    in
    {
      packages."${system}" = rec {
        default = lightning;

        lightning = pkgs.callPackage ./pkgs/lightning.nix { };
      };

      devShells."${system}".default = pkgs.mkShellNoCC {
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

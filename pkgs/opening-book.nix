{ fetchzip }:

let
  rev = "37751b08db745aa02babfa74056dd1168b9da803";
in
fetchzip {
  hash = "sha256-wRkFYhWDqGVwCFpk63OkxQ/byyW6qrmPLP62ctwrefc=";
  url = "https://github.com/official-stockfish/books/raw/${rev}/8moves_v3.pgn.zip";
}

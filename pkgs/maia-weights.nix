{
  lib,
  fetchurl,
  linkFarm,
}:

let
  rev = "749204cf5979ce7f8b0412e804a4ee7c83c49ff8";
in
linkFarm "maia-weights" (
  lib.mapAttrsToList
    (weight: hash: {
      name = "maia-${weight}.pb.gz";
      path = fetchurl {
        inherit hash;
        url = "https://github.com/CSSLab/maia-chess/raw/${rev}/maia_weights/maia-${weight}.pb.gz";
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
)

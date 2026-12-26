{ pkgs, treefmt-nix }:

treefmt-nix.lib.mkWrapper pkgs {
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
}

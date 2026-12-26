{
  lib,
  stdenvNoCC,
  zig,
}:

stdenvNoCC.mkDerivation {
  pname = "lightning";
  version = "0.0.1";

  src = lib.fileset.toSource {
    root = ../.;
    fileset = lib.fileset.unions [
      ../build.zig
      ../build.zig.zon
      ../src
    ];
  };

  nativeBuildInputs = [ zig ];

  dontConfigure = true;
  dontInstall = true;

  buildPhase = ''
    HOME="$TMPDIR" zig build \
      --release=fast \
      --prefix "$out" \
      --cache-dir "$TMPDIR/zig-cache" \
      --summary all \
      --verbose
  '';

  meta = {
    description = "A chess engine.";
    homepage = "https://github.com/vkcku/lightning";
    license = lib.licenses.mit;
    maintainers = [
      {
        name = "vkcku";
        github = "vkcku";
      }
    ];
    mainProgram = "lightning";
    platforms = zig.meta.platforms;
  };
}

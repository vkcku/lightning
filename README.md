# Lightning

A HCE (hand-crafted evaluation) chess engine named after
[Viswanathan Anand a.k.a the Lightning Kid](https://en.wikipedia.org/wiki/Viswanathan_Anand).

## Building

The only dependency for building the engine is Zig. This has been tested on Zig
version `0.17.1`. If you use `nix`, you can also build it with `nix build`.

## Development

All development is done using `nix` so it is highly recommended to use Nix. If
using Nix is not an option, you may require the following dependencies:

- zig (the only dependency needed for developing/building the engine)
- stockfish (for perft debugging)
- [fastchess][fastchess] (for UCI engine compliance tests as well as running
  tournaments)
- [Leela Chess Zero][leela-chess] and [Maia Chess weights][maia-chess] (for
  running tournaments)

See `zig build -h` for all options.

[fastchess]: https://github.com/Disservin/fastchess/
[leela-chess]: https://lczero.org/
[maia-chess]: https://github.com/CSSLab/maia-chess

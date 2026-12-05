Changelog
=========



[v0.5.1]
--------

- [Chore] Relax `:rustler_precompiled` dependency to allow `0.9.x`.



[v0.5.0]
--------

- [Breaking] Raise the minimum Elixir version to `1.16`.
- [Breaking] Replace the `:yamerl_opts` option with `:schema`.
- [Breaking] Pass a schema atom to `YAML.Parser.parse/2` and `YAML.Parser.parse!/2`.
- [Breaking] Require UTF-8 input.
- [Breaking] Yield documents over 256 KB in chunks from `YAML.decode_stream/2`.
- [Improve] Speed up decoding about 10x with a Rust parser.
- [New] Add `YAML.Encoder` and `YAML.Decoder` protocols for structs.
- [New] Add `YAML.decode_file/2`, `YAML.encode_file/3` and their `!` versions.
- [New] Add custom tag support with the `:tags` option.
- [Fix] Fix aliases to flow maps and lists.
- [Fix] Fix merge keys, block scalar endings and invalid UTF-8 errors.
- [Fix] Limit alias expansion to prevent small files from consuming excessive memory.
- [Chore] Publish precompiled parser builds with checksums.



[v0.4.0] (Retired)
------------------

- [Chore] Retired because the precompiled parser builds were failing. Use v0.5.0 instead.



[v0.3.0]
--------

- [Breaking] Return a single document directly from `YAML.decode/2`.
- [New] Add YAML encoding, iodata and streaming APIs.
- [New] Add a `:sort_maps` encoding option.
- [New] Add `YAML.EncodeError` with type and location details.
- [Fix] Return parser and option errors instead of crashing.



[v0.2.0]
--------

- [Breaking] Return a list of documents from `YAML.decode/2`.
- [Breaking] Raise the minimum Elixir version to `1.14`.
- [Chore] Update yamerl to `~> 0.10`.
- [New] Add options for document selection, detailed AST output, merge keys and atomized keys.
- [New] Add `YAML.ArgumentError` for invalid options.



[v0.1.0]
--------

- First release of YAML.



[Unreleased]: https://github.com/sruplex/yaml-elixir/compare/v0.5.1...HEAD
[v0.5.1]: https://github.com/sruplex/yaml-elixir/compare/v0.5.0...v0.5.1
[v0.5.0]: https://github.com/sruplex/yaml-elixir/compare/v0.3.0...v0.5.0
[v0.4.0]: https://github.com/sruplex/yaml-elixir/commit/feeaf37ee8be19c23e197519f5ff89929ac1ce2c
[v0.3.0]: https://github.com/sruplex/yaml-elixir/compare/v0.2.0...v0.3.0
[v0.2.0]: https://github.com/sruplex/yaml-elixir/compare/v0.1.0...v0.2.0
[v0.1.0]: https://github.com/sruplex/yaml-elixir/releases/tag/v0.1.0

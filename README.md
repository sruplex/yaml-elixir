<!-- Heading: start -->
<a href="https://yaml.hexdocs.pm">
  <h1>
    <img src="media/logo.svg" alt="YAML" width="250">
  </h1>
</a>
<!-- Heading: end -->

[![CI](https://github.com/sruplex/yaml-elixir/actions/workflows/ci.yml/badge.svg)](https://github.com/sruplex/yaml-elixir/actions/workflows/ci.yml)
[![Docs](https://img.shields.io/badge/docs-hexdocs-blue.svg)](https://hexdocs.pm/yaml)
[![Downloads](https://img.shields.io/hexpm/dt/yaml.svg)](https://hex.pm/packages/yaml)
[![Version](https://img.shields.io/hexpm/v/yaml.svg)](https://hex.pm/packages/yaml)
[![License](https://img.shields.io/hexpm/l/yaml.svg)](LICENSE)

> Super-fast YAML parser and encoder for Elixir 💥

 - ⚡️ **Super Fast:** 12–38× faster than `YamlElixir` and `:yamerl` by using a precompiled Rust library
 - 🔄 **Elixir-first:** Encode and decode Elixir data with `@derive`, `:as`, and protocols for custom structs
 - 🌊 **Streaming Support:** Works with Elixir streams for both encoding and decoding large YAML documents
 - ✅ **Fully Compliant:** Passes all 400+ cases of the official YAML test suite



## Installation

Add `yaml` to your project dependencies in `mix.exs`:

```elixir
def deps do
  [{:yaml, "~> 0.5.1"}]
end
```

The Rust parser is downloaded prebuilt for your platform. To build it from source instead,
install Rust, set `YAML_BUILD=true` and add `{:rustler, "~> 0.38.0", runtime: false}` to your deps.



## Usage

### Decoding

To decode YAML, call the `YAML.decode/2` method:

```elixir
YAML.decode("name: Ada\nlangs:\n  - elixir\n  - rust\n")
# {:ok, %{"name" => "Ada", "langs" => ["elixir", "rust"]}}
```

Input with many documents returns a list:

```elixir
YAML.decode("a: 1\n---\nb: 2")
# {:ok, [%{"a" => 1}, %{"b" => 2}]}
```

### Encoding

To encode Elixir data, call the `YAML.encode/2` method:

```elixir
YAML.encode(%{"name" => "Ada", "langs" => ["elixir", "rust"]})
# {:ok, "---\nlangs:\n  - elixir\n  - rust\nname: Ada\n"}
```

### Structs

To encode your own structs, derive or implement `YAML.Encoder`:

```elixir
defmodule User do
  @derive {YAML.Encoder, only: [:name, :email]}
  defstruct [:name, :email, :password]
end

YAML.encode(%User{name: "Ada", email: "ada@example.com", password: "secret"})
# {:ok, "---\nname: Ada\nemail: ada@example.com\n"}
```

To decode into your own structs, use the `:as` option:

```elixir
YAML.decode("name: Ada\nemail: ada@example.com", as: %User{})
# {:ok, %User{name: "Ada", email: "ada@example.com", password: nil}}
```

### Streaming

To read a large file without loading it all, use `YAML.decode_stream/2`. A document over 256 KB is
read in pieces of about 256 KB:

```elixir
File.stream!("in.yml", 65_536)
|> YAML.decode_stream!()
|> Stream.each(&IO.inspect/1)
|> Stream.run()
```

To write documents one at a time, use `YAML.encode_stream/2`. Each element becomes its own
document:

```elixir
users
|> YAML.encode_stream!()
|> Stream.into(File.stream!("out.yml", [:delayed_write]))
|> Stream.run()
```

### More

For more examples, see the [Cheatsheet](guides/cheatsheet.cheatmd). Coming from YamlElixir? See
[Migrating from YamlElixir](guides/migrating_from_yaml_elixir.md).



## License

MIT, see [LICENSE](LICENSE).

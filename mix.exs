defmodule YAML.MixProject do
  use Mix.Project

  @app :yaml
  @name "YAML"
  @version "0.5.1"
  @tag "v#{@version}"
  @github "https://github.com/sruplex/yaml-elixir"
  @checksum "checksum-Elixir.YAML.Native.exs"

  def project do
    [
      # Project
      app: @app,
      version: @version,
      elixir: "~> 1.16",
      description: description(),
      package: package(),
      aliases: aliases(),
      deps: deps(),
      elixirc_paths: elixirc_paths(Mix.env()),
      dialyzer: [plt_local_path: "priv/plts", plt_core_path: "priv/plts"],

      # ExDoc
      name: @name,
      source_url: @github,
      homepage_url: @github,
      docs: [
        main: "readme",
        source_ref: @tag,
        canonical: "https://hexdocs.pm/#{@app}",
        logo: "media/logo.svg",
        assets: %{"media" => "media"},
        extras: [
          {"README.md", title: @name},
          "guides/cheatsheet.cheatmd",
          "guides/migrating_from_yaml_elixir.md",
          "CHANGELOG.md"
        ],
        groups_for_extras: [Guides: ~r/guides\//]
      ]
    ]
  end

  def application do
    [extra_applications: [:logger]]
  end

  defp deps do
    [
      {:credo, "~> 1.7", only: [:dev, :test], runtime: false},
      {:dialyxir, "~> 1.4", only: [:dev, :test], runtime: false},
      {:ex_doc, ">= 0.0.0", only: :dev},
      {:inch_ex, ">= 0.0.0", only: :dev},
      {:rustler, "~> 0.38.0", optional: true, runtime: false},
      {:rustler_precompiled, "~> 0.9", runtime: false}
    ]
  end

  defp aliases do
    [
      quality: [
        "format --check-formatted",
        "deps.unlock --check-unused",
        "hex.audit",
        "credo --strict",
        "dialyzer"
      ],
      "release.prepare": ["rustler_precompiled.download YAML.Native --all --print"],
      "release.publish": [&release_checks/1, "hex.publish"]
    ]
  end

  defp elixirc_paths(:test), do: ["lib", "test/support"]
  defp elixirc_paths(_env), do: ["lib"]

  defp description do
    "Super-fast YAML parser and encoder for Elixir"
  end

  defp package do
    [
      name: @app,
      maintainers: ["Sruplex", "Sheharyar Naseer", "Azeem Haider"],
      licenses: ["MIT"],
      files: ~w(
        mix.exs lib README.md CHANGELOG.md LICENSE #{@checksum} media/logo.svg
        native/yaml_parser/src native/yaml_parser/Cargo.toml native/yaml_parser/Cargo.lock
        native/yaml_parser/.cargo native/yaml_parser/Cross.toml
      ),
      links: %{"GitHub" => @github}
    ]
  end

  # Custom Checks
  defp release_checks(_args) do
    cond do
      git(~w[tag --list #{@tag}]) == "" ->
        Mix.raise("Tag #{@tag} doesn't exist")

      git(~w[diff --name-only #{@tag} -- native]) != "" ->
        Mix.raise("native/ has changed since #{@tag} so the NIFs need to be recompiled")

      git(~w[status --porcelain]) != "" ->
        Mix.raise("Uncommitted changes in the code")

      not checksums_match_tag?() ->
        Mix.raise("Checksum entries do not match the tag #{@tag}")

      true ->
        :ok
    end
  end

  defp checksums_match_tag? do
    with {:ok, contents} <- File.read(@checksum),
         {:ok, {:%{}, _, [_ | _] = entries}} <- Code.string_to_quoted(contents) do
      Enum.all?(entries, fn {name, _cs} -> name =~ @tag end)
    else
      _ -> false
    end
  end

  defp git(args) do
    {out, 0} = System.cmd("git", args)
    out
  end
end

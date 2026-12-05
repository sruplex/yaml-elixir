defmodule YAML.MixProject do
  use Mix.Project

  @app :yaml
  @name "YAML"
  @version "0.5.1"
  @github "https://github.com/sruplex/yaml-elixir"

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
        main: @name,
        canonical: "https://hexdocs.pm/#{@app}",
        source_ref: "v#{@version}",
        extras: [
          "README.md",
          "guides/cookbook.md",
          "guides/migrating_from_yaml_elixir.md",
          "CHANGELOG.md"
        ],
        groups_for_extras: [Guides: ~r/guides\//]
      ]
    ]
  end

  # BEAM Application
  def application do
    [extra_applications: [:logger]]
  end

  # Dependencies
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
      prepare: ["rustler_precompiled.download YAML.Native --all --print"],
      publish: [&prepare_release/1, "hex.publish"]
    ]
  end

  defp prepare_release(_args) do
    tag = "v#{@version}"
    checksum = "checksum-Elixir.YAML.Native.exs"
    ready? = fn -> File.exists?(checksum) and File.read!(checksum) =~ "-#{tag}-" end

    if git(["tag", "--list", tag]) == "", do: Mix.raise("Tag #{tag} doesn't exist")

    if git(["diff", "--name-only", tag, "--", "native"]) != "",
      do: Mix.raise("native/ changed since #{tag}, so the NIFs on GitHub don't match it")

    if git(["status", "--porcelain"]) != "", do: Mix.raise("Commit your changes first")

    unless ready?.() do
      {_, status} = System.cmd("mix", ["prepare"], into: IO.stream())

      if status != 0 or not ready?.(),
        do: Mix.raise("mix prepare failed, check every NIF build for #{tag} passed")

      git(["add", checksum])
      git(["commit", "-qm", "Add checksum for #{tag}", "--", checksum])
    end
  end

  defp git(args) do
    {out, 0} = System.cmd("git", args)
    out
  end

  # Compilation Paths
  defp elixirc_paths(:test), do: ["lib", "test/support"]
  defp elixirc_paths(_env), do: ["lib"]

  # Package Description
  defp description do
    "Super-fast YAML parser and encoder for Elixir"
  end

  # Package Information
  defp package do
    [
      name: @app,
      maintainers: ["Sruplex", "Sheharyar Naseer", "Azeem Haider"],
      licenses: ["MIT"],
      files: ~w(
        mix.exs lib README.md CHANGELOG.md LICENSE
        checksum-Elixir.YAML.Native.exs
        native/yaml_parser/src native/yaml_parser/Cargo.toml native/yaml_parser/Cargo.lock
        native/yaml_parser/.cargo native/yaml_parser/Cross.toml
      ),
      links: %{"GitHub" => @github}
    ]
  end
end

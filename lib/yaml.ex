defmodule YAML do
  @moduledoc """
  Super-fast YAML parser and encoder for Elixir.
  """
  alias YAML.ArgumentError
  alias YAML.AST.Document
  alias YAML.Chunks
  alias YAML.Decode
  alias YAML.Encode
  alias YAML.EncodeError
  alias YAML.Merge
  alias YAML.Parser
  alias YAML.ParsingError

  @typep file_error :: %File.Error{}

  @valid_schema_values [:failsafe, :json, :core, :yaml11]

  @doc """
  Decodes YAML strings into Elixir data structures or AST.
  ## Options
    * `:detailed` - controls whether to return AST with metadata or simplified data
    (default: `false`)

      * `false` (default) - returns plain Elixir maps, lists, and primitives
      * `true` - returns full AST with metadata (line numbers, column numbers, tags)

    * `:return` - selects which decoded YAML documents are returned. It may be
      one of `:auto`, `:first_document` or `:all_documents`.

        * `:auto` (default) - returns the document itself for single-document
          input, a list for multi-document input, or `nil` for empty input.
        * `:first_document` - returns only the first decoded YAML document, or
          `nil` if the input is empty.
        * `:all_documents` - returns all decoded YAML documents as a list.

    * `:enable_merge` - controls YAML merge key behavior (default: `true`)

        * `true` (default) - processes `<<` as merge keys (YAML 1.1 behavior)
        * `false` - treats `<<` as regular keys (YAML 1.2+ behavior)

    * `:atomize_keys` - controls whether map keys are converted to atoms (default: `false`)

        * `false` (default) - keeps all keys as binary strings
        * `:safe` - converts keys to atoms only if the atom already exists in the atom table
        * `true` - converts all keys to atoms (only use for trusted input)

    * `:as` - decodes each document into a struct, such as `%User{}`, or `[%User{}]` for a list.
      Keys are matched to the struct's fields, and unknown keys are ignored. A field's
      default value is the template for its value, so `%User{address: %Address{}}` decodes
      nested structs. Not supported with `detailed: true`.

    * `:tags` - a map of custom tags to 1-arity functions, such as `%{"!money" => &Decimal.new/1}`.
      Each tagged value, with scalars as strings, is replaced by the function's result. Errors
      raised by a function are not caught. Not supported with `detailed: true` (default: `%{}`)

    * `:schema` - how plain scalars are typed: `:core`, `:yaml11`, `:json` or `:failsafe` (default: `:core`)

  ## Examples

      iex> YAML.decode("- a: 1")
      {:ok, [%{"a" => 1}]}

      iex> YAML.decode("a: 1\\n---\\nb: 2")
      {:ok, [%{"a" => 1}, %{"b" => 2}]}

      iex> YAML.decode("a: 1", return: :first_document)
      {:ok, %{"a" => 1}}

      iex> YAML.decode("a: yes", schema: :yaml11)
      {:ok, %{"a" => true}}

      iex> YAML.decode("path: /home\\nport: 80", as: %URI{})
      {:ok, %URI{path: "/home", port: 80}}

      iex> YAML.decode("ids: !set [1, 1, 2]", tags: %{"!set" => &MapSet.new/1})
      {:ok, %{"ids" => MapSet.new([1, 2])}}

  A parse error has its `{line, column}`:

      iex> {:error, error} = YAML.decode("name: [Ada")
      iex> error.location
      {1, 11}

  """
  @spec decode(binary(), keyword()) ::
          {:ok, term()} | {:error, ParsingError.t() | ArgumentError.t()}
  def decode(binary, opts \\ []) when is_binary(binary) do
    with {:ok, opts} <- validate_opts(opts),
         {:ok, yaml} <- parse(binary, opts) do
      {:ok, apply_options(yaml, opts)}
    end
  end

  @doc """
  Same as `decode/2`, but raises on error.

  ## Examples

      iex> YAML.decode!("a: 1")
      %{"a" => 1}

  """
  @spec decode!(binary(), keyword()) :: term()
  def decode!(binary, opts \\ []) when is_binary(binary) do
    case decode(binary, opts) do
      {:ok, yaml} -> yaml
      {:error, error} -> raise error
    end
  end

  @doc """
  Reads and decodes the YAML file at `path`. Takes the same options as `decode/2`.

  ## Examples

      YAML.decode_file("config.yml")
      #=> {:ok, %{"port" => 4000}}

  """
  @spec decode_file(Path.t(), keyword()) ::
          {:ok, term()} | {:error, file_error() | ParsingError.t() | ArgumentError.t()}
  def decode_file(path, opts \\ []) when is_list(opts) do
    case File.read(path) do
      {:ok, binary} ->
        decode(binary, opts)

      {:error, reason} ->
        {:error,
         %File.Error{reason: reason, action: "read file", path: IO.chardata_to_string(path)}}
    end
  end

  @doc """
  Same as `decode_file/2`, but raises on error.

  ## Examples

      YAML.decode_file!("config.yml")
      #=> %{"port" => 4000}

  """
  @spec decode_file!(Path.t(), keyword()) :: term()
  def decode_file!(path, opts \\ []) when is_list(opts) do
    case decode_file(path, opts) do
      {:ok, yaml} -> yaml
      {:error, error} -> raise error
    end
  end

  @doc """
  Lazily decodes a stream of YAML text, such as `File.stream!/1`, yielding `{:ok, document}` or
  `{:error, error}` for each document. Takes the same options as `decode/2`, except `:return`.
  Raises `YAML.ArgumentError` on invalid options.

  A document over 256 KB is yielded in pieces of about 256 KB, each a list of some of its items or a
  map of some of its pairs. A long value under one key is yielded as maps of that key with part of
  its value, such as `%{"records" => [some items]}`. From its first anchor, such as `&name`, a
  document isn't cut, so its aliases work. A document that can't be cut, such as one with a very
  long line, a flow collection like `[...]` or `? key` entries, is yielded whole.

  ## Examples

      iex> stream = YAML.decode_stream(["a: 1\\n---\\n", "b: [1\\n---\\n", "c: 3\\n"])
      iex> Enum.map(stream, &elem(&1, 0))
      [:ok, :error, :ok]

  """
  @spec decode_stream(Enumerable.t(), keyword()) ::
          Enumerable.t({:ok, term()} | {:error, ParsingError.t()})
  def decode_stream(enumerable, opts \\ []) when is_list(opts) do
    if Keyword.has_key?(opts, :return) do
      raise ArgumentError.invalid_option(
              :return,
              opts[:return],
              "is not supported when streaming"
            )
    end

    opts =
      case validate_opts(opts) do
        {:ok, opts} -> Keyword.put(opts, :return, :all_documents)
        {:error, error} -> raise error
      end

    decode = fn binary ->
      with {:ok, yaml} <- parse(binary, opts), do: {:ok, apply_options(yaml, opts)}
    end

    Chunks.stream(enumerable, decode, detailed: opts[:detailed])
  end

  @doc """
  Same as `decode_stream/2`, but yields documents and raises on error.

  ## Examples

      iex> ["a: 1\\n", "---\\n", "b: 2\\n"] |> YAML.decode_stream!() |> Enum.to_list()
      [%{"a" => 1}, %{"b" => 2}]

  """
  @spec decode_stream!(Enumerable.t(), keyword()) :: Enumerable.t(term())
  def decode_stream!(enumerable, opts \\ []) when is_list(opts) do
    enumerable
    |> decode_stream(opts)
    |> Stream.map(fn
      {:ok, document} -> document
      {:error, error} -> raise error
    end)
  end

  @doc """
  Encodes Elixir data, a YAML AST document or a list of documents into YAML.

  ## Options

    * `:sort_maps` - writes map keys in sorted order instead of the map's own order (default: `false`)

  ## Types

    * Atoms are written as strings, except `nil`, `true`, `false`, `:nan`, `:"+inf"` and `:"-inf"`
    * `:nan`, `:"+inf"` and `:"-inf"` are written as `.nan`, `.inf` and `-.inf`
    * Dates and times are written as quoted ISO 8601 strings
    * Strings that could be read as another type, such as `"1.10"`, `"yes"` or `"null"`, are quoted
    * Other structs are written through `YAML.Encoder`, and return an error without an implementation

  ## Examples

      iex> YAML.encode(%{"a" => 1})
      {:ok, "---\\na: 1\\n"}

      iex> YAML.encode(%{c: 1, a: 2}, sort_maps: true)
      {:ok, "---\\na: 2\\nc: 1\\n"}

      iex> {:error, error} = YAML.encode({1, 2})
      iex> error.message
      "cannot encode tuple"

  """
  @spec encode(term(), keyword()) ::
          {:ok, binary()} | {:error, EncodeError.t() | ArgumentError.t()}
  def encode(term, opts \\ []) when is_list(opts) do
    with {:ok, iodata} <- encode_to_iodata(term, opts) do
      {:ok, IO.iodata_to_binary(iodata)}
    end
  end

  @doc """
  Same as `encode/2`, but raises on error.

  ## Examples

      iex> YAML.encode!([1, 2])
      "---\\n- 1\\n- 2\\n"

  """
  @spec encode!(term(), keyword()) :: binary()
  def encode!(term, opts \\ []) when is_list(opts) do
    case encode(term, opts) do
      {:ok, yaml} -> yaml
      {:error, error} -> raise error
    end
  end

  @doc """
  Same as `encode/2`, but returns iodata, which is faster to write to a file or socket.

  ## Examples

      iex> {:ok, iodata} = YAML.encode_to_iodata(%{"a" => 1})
      iex> IO.iodata_to_binary(iodata)
      "---\\na: 1\\n"

  """
  @spec encode_to_iodata(term(), keyword()) ::
          {:ok, iodata()} | {:error, EncodeError.t() | ArgumentError.t()}
  def encode_to_iodata(term, opts \\ []) when is_list(opts) do
    with {:ok, sort} <- validate_encode_opts(opts, false) do
      case term do
        %Document{} -> Encode.document(term)
        [%Document{} | _] -> Encode.documents(term)
        _ -> Encode.data(term, sort)
      end
    end
  end

  @doc """
  Same as `encode_to_iodata/2`, but raises on error.

  ## Examples

      File.write!("config.yml", YAML.encode_to_iodata!(data))

  """
  @spec encode_to_iodata!(term(), keyword()) :: iodata()
  def encode_to_iodata!(term, opts \\ []) when is_list(opts) do
    case encode_to_iodata(term, opts) do
      {:ok, iodata} -> iodata
      {:error, error} -> raise error
    end
  end

  @doc """
  Encodes `term` and writes it to the file at `path`. Takes the same options as `encode/2`.

  ## Examples

      YAML.encode_file(%{"port" => 4000}, "config.yml")
      #=> :ok

  """
  @spec encode_file(term(), Path.t(), keyword()) ::
          :ok | {:error, file_error() | EncodeError.t() | ArgumentError.t()}
  def encode_file(term, path, opts \\ []) when is_list(opts) do
    with {:ok, iodata} <- encode_to_iodata(term, opts) do
      case File.write(path, iodata) do
        :ok ->
          :ok

        {:error, reason} ->
          {:error,
           %File.Error{reason: reason, action: "write to file", path: IO.chardata_to_string(path)}}
      end
    end
  end

  @doc """
  Same as `encode_file/3`, but raises on error.

  ## Examples

      YAML.encode_file!(%{"port" => 4000}, "config.yml")
      #=> :ok

  """
  @spec encode_file!(term(), Path.t(), keyword()) :: :ok
  def encode_file!(term, path, opts \\ []) when is_list(opts) do
    case encode_file(term, path, opts) do
      :ok -> :ok
      {:error, error} -> raise error
    end
  end

  @doc """
  Lazily encodes each item of an enumerable as one YAML document, yielding
  `{:ok, iodata}` or `{:error, error}` for each. Raises `YAML.ArgumentError` on invalid options.

  ## Examples

      iex> [%{"a" => 1}, {1, 2}] |> YAML.encode_stream() |> Enum.map(&elem(&1, 0))
      [:ok, :error]

  """
  @spec encode_stream(Enumerable.t(), keyword()) ::
          Enumerable.t({:ok, iodata()} | {:error, EncodeError.t()})
  def encode_stream(enumerable, opts \\ []) when is_list(opts) do
    sort =
      case validate_encode_opts(opts, false) do
        {:ok, sort} -> sort
        {:error, error} -> raise error
      end

    enumerable
    |> Stream.with_index()
    |> Stream.map(fn {item, index} ->
      written =
        case item do
          %Document{} -> Encode.document(item)
          _ -> Encode.data(item, sort)
        end

      case written do
        {:error, error} -> {:error, EncodeError.prepend_location(error, index)}
        ok -> ok
      end
    end)
  end

  @doc """
  Same as `encode_stream/2`, but yields iodata and raises on error.

  ## Examples

      iex> stream = YAML.encode_stream!([%{"a" => 1}, [1, 2]])
      iex> stream |> Enum.to_list() |> IO.iodata_to_binary()
      "---\\na: 1\\n---\\n- 1\\n- 2\\n"

  To write a file:

      data
      |> YAML.encode_stream!()
      |> Stream.into(File.stream!("out.yml", [:delayed_write]))
      |> Stream.run()

  """
  @spec encode_stream!(Enumerable.t(), keyword()) :: Enumerable.t(iodata())
  def encode_stream!(enumerable, opts \\ []) when is_list(opts) do
    enumerable
    |> encode_stream(opts)
    |> Stream.map(fn
      {:ok, iodata} -> iodata
      {:error, error} -> raise error
    end)
  end

  defp validate_encode_opts([], sort), do: {:ok, sort}

  defp validate_encode_opts([{:sort_maps, v} | rest], _sort) when is_boolean(v),
    do: validate_encode_opts(rest, v)

  defp validate_encode_opts([{:sort_maps, v} | _], _sort),
    do: {:error, ArgumentError.invalid_option(:sort_maps, v, "must be a boolean")}

  defp validate_encode_opts([{key, value} | _], _sort) when is_atom(key),
    do: {:error, ArgumentError.invalid_option(key, value, "unknown option #{inspect(key)}")}

  defp validate_encode_opts([opt | _], _sort),
    do: {:error, ArgumentError.invalid_option(nil, opt, "expected a keyword list")}

  @default_opts [
    return: :auto,
    detailed: false,
    enable_merge: true,
    atomize_keys: false,
    schema: :core,
    tags: %{}
  ]

  # credo:disable-for-next-line Credo.Check.Refactor.CyclomaticComplexity
  defp validate_opts(opts) do
    @default_opts
    |> Keyword.merge(opts)
    |> Enum.reduce_while({:ok, []}, fn
      {:return, v} = opt, {:ok, acc} when v in [:auto, :all_documents, :first_document] ->
        {:cont, {:ok, [opt | acc]}}

      {:return, v}, {:ok, _acc} ->
        error =
          ArgumentError.invalid_option(
            :return,
            v,
            "must be one of [:auto, :all_documents, :first_document]"
          )

        {:halt, {:error, error}}

      {:detailed, v} = opt, {:ok, acc} when is_boolean(v) ->
        {:cont, {:ok, [opt | acc]}}

      {:detailed, v}, {:ok, _acc} ->
        error = ArgumentError.invalid_option(:detailed, v, "must be a boolean")
        {:halt, {:error, error}}

      {:enable_merge, v} = opt, {:ok, acc} when is_boolean(v) ->
        {:cont, {:ok, [opt | acc]}}

      {:enable_merge, v}, {:ok, _acc} ->
        error = ArgumentError.invalid_option(:enable_merge, v, "must be a boolean")
        {:halt, {:error, error}}

      {:atomize_keys, v} = opt, {:ok, acc} when is_boolean(v) or v == :safe ->
        {:cont, {:ok, [opt | acc]}}

      {:atomize_keys, v}, {:ok, _acc} ->
        error = ArgumentError.invalid_option(:atomize_keys, v, "must be a boolean or :safe")
        {:halt, {:error, error}}

      {:as, v} = opt, {:ok, acc} ->
        if Decode.template?(v) do
          {:cont, {:ok, [opt | acc]}}
        else
          error = ArgumentError.invalid_option(:as, v, "must be a struct or a list of one struct")
          {:halt, {:error, error}}
        end

      {:tags, v} = opt, {:ok, acc} when is_map(v) ->
        custom =
          Enum.all?(v, fn {tag, fun} ->
            is_binary(tag) and not String.starts_with?(tag, ["!!", "tag:yaml.org,2002:"]) and
              is_function(fun, 1)
          end)

        if custom do
          {:cont, {:ok, [opt | acc]}}
        else
          error =
            ArgumentError.invalid_option(
              :tags,
              v,
              ~s(must map custom tags such as "!money" to 1-arity functions)
            )

          {:halt, {:error, error}}
        end

      {:tags, v}, {:ok, _acc} ->
        error = ArgumentError.invalid_option(:tags, v, "must be a map")
        {:halt, {:error, error}}

      {:schema, v} = opt, {:ok, acc} when v in @valid_schema_values ->
        {:cont, {:ok, [opt | acc]}}

      {:schema, v}, {:ok, _acc} ->
        error =
          ArgumentError.invalid_option(
            :schema,
            v,
            "must be one of #{inspect(@valid_schema_values)}"
          )

        {:halt, {:error, error}}

      {key, val}, {:ok, _acc} ->
        error = ArgumentError.invalid_option(key, val, "unknown option #{inspect(key)}")
        {:halt, {:error, error}}
    end)
    |> case do
      {:ok, valid} ->
        cond do
          valid[:detailed] and Keyword.has_key?(valid, :as) ->
            {:error,
             ArgumentError.invalid_option(:as, valid[:as], "is not supported with detailed: true")}

          valid[:detailed] and valid[:tags] not in [nil, %{}] ->
            {:error,
             ArgumentError.invalid_option(
               :tags,
               valid[:tags],
               "is not supported with detailed: true"
             )}

          true ->
            {:ok, valid}
        end

      error ->
        error
    end
  end

  defp ast?(opts), do: opts[:detailed] or opts[:tags] != %{}

  defp parse(binary, opts) do
    if ast?(opts),
      do: Parser.parse(binary, opts[:schema]),
      else: Parser.decode(binary, opts[:schema], opts[:enable_merge])
  end

  @option_priority %{
    enable_merge: 1,
    detailed: 2,
    as: 3,
    return: 4
  }

  defp apply_options(yaml, opts) do
    opts
    |> Enum.sort_by(fn {key, _} -> Map.get(@option_priority, key, 999) end)
    |> Enum.reduce(yaml, fn
      {:return, :auto}, [] ->
        nil

      {:return, :auto}, [single] ->
        single

      {:return, :auto}, yaml ->
        yaml

      {:return, :all_documents}, yaml ->
        yaml

      {:return, :first_document}, [] ->
        nil

      {:return, :first_document}, [first | _] ->
        first

      {:detailed, true}, yaml ->
        yaml

      {:detailed, false}, yaml ->
        if ast?(opts),
          do: Parser.simplify(yaml, opts[:atomize_keys], opts[:tags]),
          else: Parser.atomize_keys(yaml, opts[:atomize_keys])

      {:enable_merge, true}, yaml ->
        if ast?(opts), do: Merge.apply(yaml), else: yaml

      {:enable_merge, false}, yaml ->
        yaml

      {:atomize_keys, _}, yaml ->
        yaml

      {:as, template}, yaml ->
        Enum.map(yaml, &Decode.as(&1, template))

      {:schema, _}, yaml ->
        yaml

      {:tags, _}, yaml ->
        yaml
    end)
  end
end

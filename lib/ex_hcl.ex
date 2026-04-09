defmodule ExHcl do
  @moduledoc """
  HCL2 parser, encoder, and manipulation library for Elixir.

  All public functions in this module form the primary API surface.  At this
  stage every function returns `{:error, :not_implemented}` — implementations
  are added incrementally in subsequent tasks.
  """

  alias ExHcl.Document

  @type parse_opt :: {:filename, String.t()} | {:format, :hcl | :json}
  @type encode_opt :: {:indent, non_neg_integer()}

  @doc """
  Parse HCL2 source text into an `ExHcl.Document`.

  ## Options

  - `:filename` — used only in error messages; defaults to `"<input>"`.
  - `:format`   — `:hcl`, `:json`, or `nil` for auto-detection.

  When format is not specified, auto-detection checks whether the input
  starts with `{"` (after stripping leading whitespace) and routes to
  the JSON parser if so.
  """
  @spec parse(String.t(), [parse_opt()]) :: {:ok, Document.t()} | {:error, term()}
  def parse(source, opts \\ []) do
    case Keyword.get(opts, :format) do
      :json ->
        ExHcl.Json.parse(source)

      :hcl ->
        ExHcl.Parser.Grammar.parse(source)

      nil ->
        if source |> String.trim_leading() |> String.starts_with?("{\"") do
          ExHcl.Json.parse(source)
        else
          ExHcl.Parser.Grammar.parse(source)
        end
    end
  end

  @doc """
  Decode (parse + validate) HCL2 source text into an `ExHcl.Document`.
  """
  @spec decode(String.t(), [parse_opt()]) :: {:ok, map()} | {:error, term()}
  def decode(source, opts \\ []) do
    with {:ok, doc} <- parse(source, opts) do
      ExHcl.Decoder.decode(doc, opts)
    end
  end

  @doc """
  Encode an `ExHcl.Document` to an HCL2 string.
  """
  @spec encode(Document.t()) :: {:ok, String.t()} | {:error, term()}
  def encode(%Document{} = doc) do
    ExHcl.Encoder.encode(doc)
  end

  @doc """
  Encode an `ExHcl.Document` to an iodata representation.
  """
  @spec encode_to_iodata(Document.t()) :: {:ok, iodata()} | {:error, term()}
  def encode_to_iodata(%Document{} = doc) do
    ExHcl.Encoder.to_iodata(doc)
  end

  @doc """
  Walk every node in an `ExHcl.Document`, calling `fun` on each.

  `fun` receives each body node (Attr or Block) and should return a
  replacement node.  Block bodies are recursed into automatically.
  """
  @spec walk(Document.t(), (term() -> term())) :: Document.t()
  def walk(%Document{body: body} = doc, fun) do
    %{doc | body: walk_nodes(body, fun)}
  end

  defp walk_nodes(nodes, fun) do
    Enum.map(nodes, fn node ->
      node = fun.(node)

      case node do
        %ExHcl.Block{body: body} = block ->
          %{block | body: walk_nodes(body, fun)}

        other ->
          other
      end
    end)
  end

  @doc """
  Convert an `ExHcl.Document` to a template representation.

  Returns `{template_doc, variables}` where `template_doc` has all literal
  attribute values replaced by `var.<var_name>` interpolations and `variables`
  is a map of `%{var_name => %{type: type, example: value}}`.
  """
  @spec to_template(Document.t()) :: {Document.t(), map()}
  def to_template(%Document{} = doc), do: ExHcl.Template.to_template(doc)

  @doc """
  Fill template variables in an `ExHcl.Document` with values from `values`.
  """
  @spec fill_template(Document.t(), map()) :: {:ok, Document.t()} | {:error, term()}
  def fill_template(%Document{} = doc, values), do: ExHcl.Template.fill_template(doc, values)
end

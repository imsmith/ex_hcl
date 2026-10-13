defmodule ExHcl do
  @moduledoc """
  HCL2 parser, encoder, and manipulation library for Elixir.

  Treats HCL the way Jason treats JSON — parse to native structs, navigate
  with `get_in`/`put_in`, enumerate with `Enum`, transform with `walk/2`,
  encode back to valid HCL with comments preserved.

  Two inputs (native HCL, HCL JSON) converge on one `ExHcl.Document` tree.
  Four outputs (maps, HCL text, path queries, templates) diverge from it.

  ## Types

  ExHcl requires Elixir 1.20 and compiles with `warnings_as_errors`, so the
  set-theoretic type checker gates every build.  The checker infers types
  from patterns, guards, and calls across modules; it does not read `@spec`.
  Every public function still carries a `@spec`, and the shared node types
  below (`t:body_node/0`, `t:expr/0`) are what the struct fields are
  declared against.  Specs serve ExDoc and Dialyzer today and will be the
  basis for signatures once Elixir ships user-provided type annotations.
  """

  alias ExHcl.{Attr, Block, Comment, Document, Literal, Unevaluated}

  @typedoc "A node in a document or block body."
  @type body_node :: Attr.t() | Block.t() | Comment.t()

  @typedoc """
  An expression node as produced by the parser.

  Lists and string-keyed maps hold nested expressions for tuple and object
  literals.  Bare scalars appear when a decoded value is written back into
  the tree.
  """
  @type expr ::
          Literal.t()
          | Unevaluated.t()
          | ExHcl.Expr.BinaryOp.t()
          | ExHcl.Expr.Conditional.t()
          | ExHcl.Expr.ForExpr.t()
          | ExHcl.Expr.FuncCall.t()
          | ExHcl.Expr.GetAttr.t()
          | ExHcl.Expr.Index.t()
          | ExHcl.Expr.Splat.t()
          | ExHcl.Expr.TemplateExpr.t()
          | ExHcl.Expr.UnaryOp.t()
          | ExHcl.Expr.VarAccess.t()
          | [expr()]
          | %{optional(String.t()) => expr()}
          | String.t()
          | number()
          | boolean()
          | nil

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

  ## Examples

      iex> {:ok, doc} = ExHcl.parse(~s(name = "hello"))
      iex> [attr] = doc.body
      iex> attr.name
      "name"
      iex> attr.expr.value
      "hello"

      iex> {:ok, doc} = ExHcl.parse(~s({"name": "hello"}), format: :json)
      iex> [attr] = doc.body
      iex> attr.name
      "name"

  """
  @spec parse(String.t(), [parse_opt()]) :: {:ok, Document.t()} | {:error, term()}
  def parse(source, opts \\ []) do
    max = ExHcl.Limits.max_input_bytes()

    if byte_size(source) > max do
      {:error, {:input_too_large, byte_size(source), max}}
    else
      parse_checked(source, opts)
    end
  end

  defp parse_checked(source, opts) do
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
  Parse and decode HCL2 source text into plain Elixir maps.

  Blocks nest by type and labels.  Expressions are evaluated when
  `vars` are provided.  Functions are resolved through `ExHcl.Functions`.

  ## Examples

      iex> {:ok, map} = ExHcl.decode(~s(region = "us-east-1"))
      iex> map
      %{"region" => "us-east-1"}

      iex> {:ok, map} = ExHcl.decode(~s(count = 3))
      iex> map
      %{"count" => 3}

  """
  @spec decode(String.t(), [parse_opt()]) :: {:ok, map()} | {:error, term()}
  def decode(source, opts \\ []) do
    with {:ok, doc} <- parse(source, opts) do
      ExHcl.Decoder.decode(doc, opts)
    end
  end

  @doc """
  Encode an `ExHcl.Document` to an HCL2 string.

  ## Examples

      iex> {:ok, doc} = ExHcl.parse(~s(name = "hello"))
      iex> {:ok, text} = ExHcl.encode(doc)
      iex> text
      "name = \\"hello\\"\\n"

  """
  @spec encode(Document.t()) :: {:ok, String.t()} | {:error, term()}
  def encode(%Document{} = doc) do
    ExHcl.Encoder.encode(doc)
  end

  @doc """
  Encode an `ExHcl.Document` to an iodata representation.

  ## Examples

      iex> {:ok, doc} = ExHcl.parse("x = 1")
      iex> {:ok, iodata} = ExHcl.encode_to_iodata(doc)
      iex> IO.iodata_to_binary(iodata)
      "x = 1\\n"

  """
  @spec encode_to_iodata(Document.t()) :: {:ok, iodata()} | {:error, term()}
  def encode_to_iodata(%Document{} = doc) do
    ExHcl.Encoder.to_iodata(doc)
  end

  @doc """
  Walk every node in an `ExHcl.Document`, calling `fun` on each.

  `fun` receives each body node (Attr or Block) and should return a
  replacement node.  Block bodies are recursed into automatically.

  ## Examples

      iex> {:ok, doc} = ExHcl.parse("x = 1\\ny = 2")
      iex> updated = ExHcl.walk(doc, fn
      ...>   %ExHcl.Attr{name: "x"} = attr ->
      ...>     %{attr | expr: %ExHcl.Literal{value: 99, raw: "99"}}
      ...>   node -> node
      ...> end)
      iex> [x_attr | _] = updated.body
      iex> x_attr.expr.value
      99

  """
  @spec walk(Document.t(), (body_node() -> body_node())) :: Document.t()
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
  is a map of `%{path_list => %{type: type, example: value}}`.

  ## Examples

      iex> {:ok, doc} = ExHcl.parse(~s(region = "us-east-1"))
      iex> {_tmpl, vars} = ExHcl.to_template(doc)
      iex> vars[["region"]]
      %{type: :string, example: "us-east-1"}

  """
  @spec to_template(Document.t()) :: {Document.t(), ExHcl.Template.variables()}
  def to_template(%Document{} = doc), do: ExHcl.Template.to_template(doc)

  @doc """
  Fill template variables in an `ExHcl.Document` with values from `values`.

  Values are keyed by the underscore-joined variable name (e.g., `"region"`
  for a top-level attr, `"resource_aws_instance_web_ami"` for a nested one).

  ## Examples

      iex> {:ok, doc} = ExHcl.parse(~s(region = "us-east-1"))
      iex> {tmpl, _vars} = ExHcl.to_template(doc)
      iex> {:ok, filled} = ExHcl.fill_template(tmpl, %{"region" => "eu-west-1"})
      iex> [attr] = filled.body
      iex> attr.expr.value
      "eu-west-1"

  """
  @spec fill_template(Document.t(), %{optional(String.t()) => term()}) ::
          {:ok, Document.t()} | {:error, term()}
  def fill_template(%Document{} = doc, values), do: ExHcl.Template.fill_template(doc, values)
end

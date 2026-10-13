defmodule ExHcl.Template do
  @moduledoc """
  Templating support for `ExHcl.Document`.

  `to_template/1` converts a document into a template by replacing all literal
  attribute values with `var.<path>` interpolations and returns a variable map
  with type metadata.

  `fill_template/2` takes a template document and a map of variable values,
  performs type checking, and returns a filled document.
  """

  alias ExHcl.{Attr, Block, Document, Literal}
  alias ExHcl.Expr.{TemplateExpr, VarAccess}

  @typedoc "Coarse HCL value type inferred from a literal."
  @type var_type :: :string | :number | :bool | :list | :map | :any

  @typedoc "Variables extracted by `to_template/1`, keyed by attribute path."
  @type variables :: %{optional([String.t()]) => %{type: var_type(), example: term()}}

  @doc """
  Convert a `%Document{}` to a template representation.

  Returns `{template_doc, variables}` where:
  - `template_doc` has all literal attribute values replaced by `var.<var_name>` expressions
  - `variables` is a map of `%{path => %{type: type, example: value}}`

  ## Examples

      iex> {:ok, doc} = ExHcl.parse("count = 3")
      iex> {tmpl, vars} = ExHcl.Template.to_template(doc)
      iex> vars
      %{["count"] => %{type: :number, example: 3}}
      iex> [attr] = tmpl.body
      iex> attr.expr
      %ExHcl.Expr.TemplateExpr{parts: [%ExHcl.Expr.VarAccess{name: "var", keys: ["count"]}]}

  """
  @spec to_template(Document.t()) :: {Document.t(), variables()}
  def to_template(%Document{body: body} = doc) do
    {new_body, variables} = walk_body(body, [], %{})
    {%{doc | body: new_body}, variables}
  end

  @doc """
  Fill template variables in a `%Document{}` with the given values.

  Returns `{:ok, doc}` on success, or `{:error, reason}` on type mismatch.
  Attributes whose var_name is not found in `values` are left unchanged.

  ## Examples

      iex> {:ok, doc} = ExHcl.parse("count = 3")
      iex> {tmpl, _vars} = ExHcl.Template.to_template(doc)
      iex> ExHcl.Template.fill_template(tmpl, %{"count" => "three"})
      {:error, {:type_mismatch, "count", :number, :string}}

  """
  @spec fill_template(Document.t(), %{optional(String.t()) => term()}) ::
          {:ok, Document.t()} | {:error, term()}
  def fill_template(%Document{body: body} = doc, values) do
    case fill_body(body, values) do
      {:ok, new_body} -> {:ok, %{doc | body: new_body}}
      {:error, _} = err -> err
    end
  end

  # --- to_template internals ---

  defp walk_body(nodes, path, acc) do
    Enum.reduce(nodes, {[], acc}, fn node, {body_acc, vars_acc} ->
      {new_node, new_vars} = walk_node(node, path, vars_acc)
      {body_acc ++ [new_node], new_vars}
    end)
  end

  defp walk_node(%Attr{name: name, expr: %Literal{value: value}} = attr, path, acc) do
    var_name = build_var_name(path, name)
    type = infer_type(value)

    template_expr = %TemplateExpr{
      parts: [%VarAccess{name: "var", keys: [var_name]}]
    }

    full_path = path ++ [name]
    new_attr = %{attr | expr: template_expr, meta: Map.put(attr.meta, :expected_type, type)}
    new_acc = Map.put(acc, full_path, %{type: type, example: value})
    {new_attr, new_acc}
  end

  defp walk_node(%Attr{} = attr, _path, acc) do
    # Non-literal expression — leave unchanged
    {attr, acc}
  end

  defp walk_node(%Block{type: type, labels: labels, body: body} = block, path, acc) do
    block_path = path ++ [type] ++ labels
    {new_body, new_acc} = walk_body(body, block_path, acc)
    {%{block | body: new_body}, new_acc}
  end

  defp walk_node(node, _path, acc) do
    {node, acc}
  end

  defp build_var_name([], name), do: name
  defp build_var_name(path, name), do: Enum.join(path ++ [name], "_")

  # --- fill_template internals ---

  defp fill_body(nodes, values) do
    Enum.reduce_while(nodes, {:ok, []}, fn node, {:ok, acc} ->
      case fill_node(node, values) do
        {:ok, new_node} -> {:cont, {:ok, acc ++ [new_node]}}
        {:error, _} = err -> {:halt, err}
      end
    end)
  end

  defp fill_node(
         %Attr{
           name: name,
           expr: %TemplateExpr{parts: [%VarAccess{name: "var", keys: [var_name]}]},
           meta: meta
         } = attr,
         values
       ) do
    case Map.fetch(values, var_name) do
      :error ->
        # Not in values — leave unchanged
        {:ok, attr}

      {:ok, value} ->
        expected_type = Map.get(meta, :expected_type, :any)

        if type_matches?(expected_type, value) do
          new_expr = %Literal{value: value, raw: encode_raw(value)}
          {:ok, %{attr | expr: new_expr}}
        else
          got_type = infer_type(value)
          {:error, {:type_mismatch, name, expected_type, got_type}}
        end
    end
  end

  defp fill_node(%Block{body: body} = block, values) do
    case fill_body(body, values) do
      {:ok, new_body} -> {:ok, %{block | body: new_body}}
      {:error, _} = err -> err
    end
  end

  defp fill_node(node, _values), do: {:ok, node}

  # --- Type inference ---

  defp infer_type(v) when is_boolean(v), do: :bool
  defp infer_type(v) when is_binary(v), do: :string
  defp infer_type(v) when is_integer(v), do: :number
  defp infer_type(v) when is_float(v), do: :number
  defp infer_type(v) when is_list(v), do: :list
  defp infer_type(v) when is_map(v), do: :map
  defp infer_type(_), do: :any

  # --- Type checking ---

  defp type_matches?(:any, _), do: true
  defp type_matches?(:string, v) when is_binary(v), do: true
  defp type_matches?(:number, v) when is_number(v), do: true
  defp type_matches?(:bool, v) when is_boolean(v), do: true
  defp type_matches?(:list, v) when is_list(v), do: true
  defp type_matches?(:map, v) when is_map(v), do: true
  defp type_matches?(_, _), do: false

  # --- Raw encoding for fill ---

  defp encode_raw(v) when is_binary(v), do: ~s("#{String.replace(v, "\"", "\\\"")}")
  defp encode_raw(v) when is_integer(v), do: Integer.to_string(v)
  defp encode_raw(v) when is_float(v), do: Float.to_string(v)
  defp encode_raw(true), do: "true"
  defp encode_raw(false), do: "false"
  defp encode_raw(nil), do: "null"
  defp encode_raw(_), do: nil
end

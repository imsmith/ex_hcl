defmodule ExHcl.Encoder do
  @moduledoc """
  Serializes an `ExHcl.Document` tree back to HCL2 text.

  Uses iodata internally for performance.  `encode/1` returns a binary
  string; `to_iodata/1` returns the raw iodata list.
  """

  alias ExHcl.{Attr, Block, Comment, Document, Literal}

  alias ExHcl.Expr.{
    BinaryOp,
    Conditional,
    ForExpr,
    FuncCall,
    GetAttr,
    Index,
    Splat,
    TemplateExpr,
    UnaryOp,
    VarAccess
  }

  @doc """
  Encode a document tree to an HCL2 string.

  ## Examples

      iex> alias ExHcl.{Document, Attr, Literal}
      iex> doc = %Document{body: [%Attr{name: "x", expr: %Literal{value: 1, raw: "1"}}]}
      iex> {:ok, text} = ExHcl.Encoder.encode(doc)
      iex> text
      "x = 1\\n"

  """
  @spec encode(Document.t()) :: {:ok, String.t()}
  def encode(%Document{} = doc) do
    {:ok, iodata} = to_iodata(doc)
    {:ok, IO.iodata_to_binary(iodata)}
  end

  @doc """
  Encode a document tree to iodata for efficient I/O.
  """
  @spec to_iodata(Document.t()) :: {:ok, iodata()}
  def to_iodata(%Document{body: body}) do
    {:ok, encode_body(body, 0)}
  end

  # --- Body encoding ---

  defp encode_body(body, depth) do
    body
    |> Enum.with_index()
    |> Enum.map(fn {elem, idx} ->
      encode_body_elem(elem, depth, idx)
    end)
    |> Enum.reject(&is_nil/1)
    |> join_body_elements()
  end

  defp join_body_elements(elements), do: elements

  defp encode_body_elem(%Comment{} = comment, depth, _idx) do
    encode_standalone_comment(comment, depth)
  end

  defp encode_body_elem(%Attr{} = attr, depth, _idx) do
    encode_attr(attr, depth)
  end

  defp encode_body_elem(%Block{} = block, depth, idx) do
    parts = []

    # Blank line before blocks unless first element
    parts = if idx > 0, do: ["\n" | parts], else: parts

    parts = [parts | encode_block(block, depth)]
    parts
  end

  # --- Attribute encoding ---

  defp encode_attr(%Attr{name: name, expr: expr, comments: comments}, depth) do
    indent = indent(depth)
    leading = encode_leading_comments(comments, depth)
    inline = encode_inline_comment(comments)

    value = encode_expr(expr)
    line = [indent, name, " = ", value]

    line =
      case inline do
        nil -> line
        comment_text -> [line, " ", comment_text]
      end

    case leading do
      [] -> [line, "\n"]
      parts -> [parts, line, "\n"]
    end
  end

  # --- Block encoding ---

  defp encode_block(%Block{type: type, labels: labels, body: body, comments: comments}, depth) do
    indent = indent(depth)
    leading = encode_leading_comments(comments, depth)
    inline = encode_inline_comment(comments)

    header = [indent, type]

    header =
      Enum.reduce(labels, header, fn label, acc ->
        [acc, " ", ?", label, ?"]
      end)

    header = [header, " {"]

    header =
      case inline do
        nil -> header
        comment_text -> [header, " ", comment_text]
      end

    inner = encode_body(body, depth + 1)
    closing = [indent, "}"]

    result =
      case inner do
        [] -> [header, "\n", closing, "\n"]
        _ -> [header, "\n", inner, closing, "\n"]
      end

    case leading do
      [] -> result
      parts -> [parts | result]
    end
  end

  # --- Comment encoding ---

  defp encode_standalone_comment(%Comment{text: text, position: pos}, depth)
       when pos in [:floating, :leading] do
    indent = indent(depth)
    [indent, text, "\n"]
  end

  defp encode_standalone_comment(%Comment{text: text}, depth) do
    indent = indent(depth)
    [indent, text, "\n"]
  end

  defp encode_leading_comments(comments, depth) do
    comments
    |> Enum.filter(&(&1.position == :leading))
    |> Enum.map(fn %Comment{text: text} ->
      [indent(depth), text, "\n"]
    end)
  end

  defp encode_inline_comment(comments) do
    case Enum.find(comments, &(&1.position in [:inline, :trailing])) do
      %Comment{text: text} -> text
      nil -> nil
    end
  end

  # --- Expression encoding ---

  defp encode_expr(%Literal{raw: raw}) when is_binary(raw) and raw != "" do
    raw
  end

  defp encode_expr(%Literal{value: value}) do
    encode_literal_value(value)
  end

  defp encode_expr(%VarAccess{name: name, keys: keys}) do
    Enum.join([name | keys], ".")
  end

  defp encode_expr(%GetAttr{expr: expr, key: key}) do
    [encode_expr(expr), ".", key]
  end

  defp encode_expr(%Index{expr: expr, index: index}) do
    [encode_expr(expr), "[", encode_expr(index), "]"]
  end

  defp encode_expr(%BinaryOp{op: op, left: left, right: right}) do
    [encode_expr(left), " ", op_symbol(op), " ", encode_expr(right)]
  end

  defp encode_expr(%UnaryOp{op: op, operand: operand}) do
    case op do
      op when op in [:-, :negate] -> ["-", encode_expr(operand)]
      op when op in [:!, :not] -> ["!", encode_expr(operand)]
    end
  end

  defp encode_expr(%FuncCall{name: name, args: args, expand_final: expand}) do
    encoded_args = Enum.map(args, &encode_expr/1)
    joined = Enum.intersperse(encoded_args, ", ")

    if expand do
      [name, "(", joined, "...)"]
    else
      [name, "(", joined, ")"]
    end
  end

  defp encode_expr(%Conditional{condition: cond_expr, true_expr: t, false_expr: f}) do
    [encode_expr(cond_expr), " ? ", encode_expr(t), " : ", encode_expr(f)]
  end

  defp encode_expr(%ForExpr{} = fe) do
    vars =
      if fe.key_var do
        [fe.key_var, ", ", fe.val_var]
      else
        fe.val_var
      end

    cond_part =
      if fe.condition do
        [" if ", encode_expr(fe.condition)]
      else
        []
      end

    if fe.is_object do
      ["{for ", vars, " in ", encode_expr(fe.collection), " : ",
       encode_expr(fe.key_expr), " => ", encode_expr(fe.value_expr),
       cond_part, "}"]
    else
      ["[for ", vars, " in ", encode_expr(fe.collection), " : ",
       encode_expr(fe.value_expr), cond_part, "]"]
    end
  end

  defp encode_expr(%TemplateExpr{parts: parts}) do
    encoded_parts =
      Enum.map(parts, fn
        part when is_binary(part) -> escape_string(part)
        expr -> ["${", encode_expr(expr), "}"]
      end)

    [?", encoded_parts, ?"]
  end

  defp encode_expr(%Splat{expr: expr, type: type, each: each}) do
    base = encode_expr(expr)

    splat_op =
      case type do
        :full -> ["[*]"]
        :attr -> [".*"]
      end

    each_part =
      case each do
        nil -> []
        %GetAttr{key: key} -> [".", key]
        %Index{index: idx} -> ["[", encode_expr(idx), "]"]
        other -> encode_traversal(other)
      end

    [base, splat_op, each_part]
  end

  # Lists and maps that appear directly as expression values
  defp encode_expr(items) when is_list(items) do
    encoded = Enum.map(items, &encode_expr/1)
    joined = Enum.intersperse(encoded, ", ")
    ["[", joined, "]"]
  end

  defp encode_expr(items) when is_map(items) do
    entries =
      items
      |> Enum.map(fn {k, v} ->
        [encode_map_key(k), " = ", encode_expr(v)]
      end)
      |> Enum.intersperse("\n  ")

    case entries do
      [] -> "{}"
      _ -> ["{\n  ", entries, "\n}"]
    end
  end

  # Pass-through for raw values (bare strings used as identifiers, etc.)
  defp encode_expr(value) when is_binary(value) do
    [?", escape_string(value), ?"]
  end

  defp encode_expr(value) when is_integer(value) do
    Integer.to_string(value)
  end

  defp encode_expr(value) when is_float(value) do
    Float.to_string(value)
  end

  defp encode_expr(true), do: "true"
  defp encode_expr(false), do: "false"
  defp encode_expr(nil), do: "null"

  defp encode_expr(value) when is_atom(value) do
    Atom.to_string(value)
  end

  # --- Traversal chain encoding (for Splat.each) ---

  defp encode_traversal(%GetAttr{expr: inner, key: key}) do
    [encode_traversal(inner), ".", key]
  end

  defp encode_traversal(%Index{expr: inner, index: idx}) do
    [encode_traversal(inner), "[", encode_expr(idx), "]"]
  end

  defp encode_traversal(_), do: []

  # --- Literal value encoding ---

  defp encode_literal_value(value) when is_binary(value) do
    [?", escape_string(value), ?"]
  end

  defp encode_literal_value(value) when is_integer(value) do
    Integer.to_string(value)
  end

  defp encode_literal_value(value) when is_float(value) do
    Float.to_string(value)
  end

  defp encode_literal_value(true), do: "true"
  defp encode_literal_value(false), do: "false"
  defp encode_literal_value(nil), do: "null"

  defp encode_literal_value(value) when is_atom(value) do
    Atom.to_string(value)
  end

  defp encode_literal_value(value) when is_list(value) do
    encoded = Enum.map(value, &encode_expr/1)
    joined = Enum.intersperse(encoded, ", ")
    ["[", joined, "]"]
  end

  defp encode_literal_value(value) when is_map(value) do
    entries =
      value
      |> Enum.map(fn {k, v} ->
        [encode_map_key(k), " = ", encode_expr(v)]
      end)
      |> Enum.intersperse("\n  ")

    case entries do
      [] -> "{}"
      _ -> ["{\n  ", entries, "\n}"]
    end
  end

  # --- Helpers ---

  defp encode_map_key(key) when is_binary(key), do: key
  defp encode_map_key(key) when is_atom(key), do: Atom.to_string(key)

  defp indent(0), do: []
  defp indent(depth), do: String.duplicate("  ", depth)

  defp escape_string(str) do
    str
    |> String.replace("\\", "\\\\")
    |> String.replace("\"", "\\\"")
    |> String.replace("\n", "\\n")
    |> String.replace("\t", "\\t")
  end

  # Operator symbol map — supports both named atoms and symbol atoms
  @op_symbols %{
    # Symbol atoms (used by the parser/decoder)
    :+ => "+",
    :- => "-",
    :* => "*",
    :/ => "/",
    :% => "%",
    :== => "==",
    :!= => "!=",
    :< => "<",
    :> => ">",
    :<= => "<=",
    :>= => ">=",
    :&& => "&&",
    :|| => "||",
    # Named atoms (from task spec)
    :add => "+",
    :subtract => "-",
    :multiply => "*",
    :divide => "/",
    :modulo => "%",
    :eq => "==",
    :neq => "!=",
    :lt => "<",
    :gt => ">",
    :lte => "<=",
    :gte => ">=",
    :and => "&&",
    :or => "||"
  }

  defp op_symbol(op) do
    Map.fetch!(@op_symbols, op)
  end
end

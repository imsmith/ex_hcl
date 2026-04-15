defmodule ExHcl.Decoder do
  @moduledoc """
  Transforms an `ExHcl.Document` AST into plain Elixir maps with optional
  expression evaluation.

  Attributes become key-value pairs.  Blocks nest via their type and labels.
  Multiple blocks of the same type are deep-merged.  Comments are discarded.

  Expressions are evaluated when possible.  Unresolvable expressions produce
  `%ExHcl.Unevaluated{}` sentinel values.
  """

  alias ExHcl.{Attr, Block, Comment, Document, Literal, Unevaluated}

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

  @type opt :: {:vars, map()}

  @doc """
  Decode a document tree into a plain Elixir map.

  ## Options

    * `:vars` — a map of variable bindings for expression evaluation

  Functions are resolved through `ExHcl.Functions`, which provides a curated
  registry of safe, pure data transformations.  See `ExHcl.Functions` for
  details on registering custom functions.

  ## Examples

      iex> alias ExHcl.{Document, Attr, Literal}
      iex> doc = %Document{body: [%Attr{name: "x", expr: %Literal{value: 42}}]}
      iex> {:ok, map} = ExHcl.Decoder.decode(doc)
      iex> map
      %{"x" => 42}

  """
  @spec decode(Document.t(), [opt()]) :: {:ok, map()}
  def decode(%Document{body: body}, opts \\ []) do
    ctx = %{
      vars: Keyword.get(opts, :vars, %{})
    }

    {:ok, decode_body(body, ctx)}
  end

  # --- Body decoding ---

  defp decode_body(body, ctx) do
    body
    |> Enum.reject(&is_struct(&1, Comment))
    |> Enum.reduce(%{}, fn node, acc ->
      case node do
        %Attr{name: name, expr: expr} ->
          Map.put(acc, name, eval_expr(expr, ctx))

        %Block{type: type, labels: labels, body: block_body} ->
          inner = decode_body(block_body, ctx)
          nested = wrap_labels(labels, inner)
          deep_merge(acc, %{type => nested})
      end
    end)
  end

  defp wrap_labels([], inner), do: inner

  defp wrap_labels([label | rest], inner) do
    %{label => wrap_labels(rest, inner)}
  end

  # --- Deep merge ---

  defp deep_merge(left, right) when is_map(left) and is_map(right) do
    Map.merge(left, right, fn _key, v1, v2 ->
      deep_merge(v1, v2)
    end)
  end

  defp deep_merge(_left, right), do: right

  # --- Expression evaluation ---

  defp eval_expr(%Literal{value: v}, _ctx), do: v

  defp eval_expr(%VarAccess{name: name, keys: keys}, ctx) do
    path = [name | keys]
    source = Enum.join(path, ".")

    case get_nested(ctx.vars, path) do
      {:ok, value} -> value
      :error -> %Unevaluated{source: source, node: %VarAccess{name: name, keys: keys}}
    end
  end

  defp eval_expr(%GetAttr{expr: expr, key: key}, ctx) do
    base = eval_expr(expr, ctx)

    cond do
      is_struct(base, Unevaluated) ->
        source = "#{base.source}.#{key}"
        %Unevaluated{source: source, node: %GetAttr{expr: expr, key: key}}

      is_map(base) ->
        Map.get(base, key)

      true ->
        %Unevaluated{source: "getattr", node: %GetAttr{expr: expr, key: key}}
    end
  end

  defp eval_expr(%BinaryOp{op: op, left: left, right: right}, ctx) do
    l = eval_expr(left, ctx)
    r = eval_expr(right, ctx)

    if is_struct(l, Unevaluated) or is_struct(r, Unevaluated) do
      %Unevaluated{
        source: "binary_op(#{op})",
        node: %BinaryOp{op: op, left: left, right: right}
      }
    else
      apply_binary_op(op, l, r)
    end
  end

  defp eval_expr(%UnaryOp{op: op, operand: operand}, ctx) do
    val = eval_expr(operand, ctx)

    if is_struct(val, Unevaluated) do
      %Unevaluated{source: "unary_op(#{op})", node: %UnaryOp{op: op, operand: operand}}
    else
      apply_unary_op(op, val)
    end
  end

  defp eval_expr(%FuncCall{name: name, args: args}, ctx) do
    evaluated_args = Enum.map(args, &eval_expr(&1, ctx))

    if Enum.any?(evaluated_args, &is_struct(&1, Unevaluated)) do
      %Unevaluated{source: "#{name}()", node: %FuncCall{name: name, args: args}}
    else
      case ExHcl.Functions.call(name, evaluated_args) do
        {:ok, result} -> result
        {:error, _} -> %Unevaluated{source: "#{name}()", node: %FuncCall{name: name, args: args}}
      end
    end
  end

  defp eval_expr(%Conditional{condition: cond_expr, true_expr: t, false_expr: f}, ctx) do
    cond_val = eval_expr(cond_expr, ctx)

    cond do
      is_struct(cond_val, Unevaluated) ->
        %Unevaluated{
          source: "conditional",
          node: %Conditional{condition: cond_expr, true_expr: t, false_expr: f}
        }

      cond_val ->
        eval_expr(t, ctx)

      true ->
        eval_expr(f, ctx)
    end
  end

  defp eval_expr(%ForExpr{} = node, ctx) do
    collection = eval_expr(node.collection, ctx)

    if is_struct(collection, Unevaluated) do
      %Unevaluated{source: "for", node: node}
    else
      items = if is_map(collection), do: Map.to_list(collection), else: collection
      max_iter = ExHcl.Limits.max_for_iterations()

      if length(items) > max_iter do
        %Unevaluated{
          source: "for (collection exceeds #{max_iter} items)",
          node: node
        }
      else
        results =
          items
          |> Enum.with_index()
          |> Enum.reduce([], fn {item, idx}, acc ->
            {key_bind, val_bind} = for_bindings(node, item, idx)
            inner_ctx = bind_for_vars(ctx, node, key_bind, val_bind)

            if node.condition do
              cond_val = eval_expr(node.condition, inner_ctx)

              if cond_val do
                [eval_for_item(node, inner_ctx) | acc]
              else
                acc
              end
            else
              [eval_for_item(node, inner_ctx) | acc]
            end
          end)
          |> Enum.reverse()

        if node.is_object do
          Map.new(results)
        else
          results
        end
      end
    end
  end

  defp eval_expr(%TemplateExpr{parts: parts}, ctx) do
    evaluated = Enum.map(parts, fn
      part when is_binary(part) -> part
      expr -> eval_expr(expr, ctx)
    end)

    if Enum.any?(evaluated, &is_struct(&1, Unevaluated)) do
      %Unevaluated{source: "template", node: %TemplateExpr{parts: parts}}
    else
      evaluated
      |> Enum.map(&to_string/1)
      |> Enum.join()
    end
  end

  defp eval_expr(%Index{expr: expr, index: index_expr}, ctx) do
    base = eval_expr(expr, ctx)
    idx = eval_expr(index_expr, ctx)

    cond do
      is_struct(base, Unevaluated) or is_struct(idx, Unevaluated) ->
        %Unevaluated{source: "index", node: %Index{expr: expr, index: index_expr}}

      is_list(base) and is_integer(idx) ->
        Enum.at(base, idx)

      is_map(base) ->
        Map.get(base, idx)

      true ->
        %Unevaluated{source: "index", node: %Index{expr: expr, index: index_expr}}
    end
  end

  defp eval_expr(%Splat{} = node, _ctx) do
    %Unevaluated{source: "splat", node: node}
  end

  # Lists
  defp eval_expr(items, ctx) when is_list(items) do
    Enum.map(items, &eval_expr(&1, ctx))
  end

  # Maps (object expressions represented as plain maps in the AST)
  defp eval_expr(items, ctx) when is_map(items) do
    Map.new(items, fn {k, v} -> {k, eval_expr(v, ctx)} end)
  end

  # Pass-through for raw values (strings, numbers, booleans, nil)
  defp eval_expr(value, _ctx), do: value

  # --- Binary operator application ---

  defp apply_binary_op(:+, l, r), do: l + r
  defp apply_binary_op(:-, l, r), do: l - r
  defp apply_binary_op(:*, l, r), do: l * r
  defp apply_binary_op(:/, _l, 0), do: %Unevaluated{source: "division_by_zero", node: nil}
  defp apply_binary_op(:/, _l, +0.0), do: %Unevaluated{source: "division_by_zero", node: nil}
  defp apply_binary_op(:/, l, r), do: l / r
  defp apply_binary_op(:%, _l, 0), do: %Unevaluated{source: "modulo_by_zero", node: nil}
  defp apply_binary_op(:%, l, r), do: rem(l, r)
  defp apply_binary_op(:==, l, r), do: l == r
  defp apply_binary_op(:!=, l, r), do: l != r
  defp apply_binary_op(:<, l, r), do: l < r
  defp apply_binary_op(:>, l, r), do: l > r
  defp apply_binary_op(:<=, l, r), do: l <= r
  defp apply_binary_op(:>=, l, r), do: l >= r
  defp apply_binary_op(:&&, l, r), do: l && r
  defp apply_binary_op(:||, l, r), do: l || r

  # --- Unary operator application ---

  defp apply_unary_op(:-, val), do: -val
  defp apply_unary_op(:!, val), do: !val

  # --- For expression helpers ---

  defp for_bindings(node, item, idx) do
    if node.key_var do
      case item do
        {k, v} -> {k, v}
        v -> {idx, v}
      end
    else
      {idx, item}
    end
  end

  defp bind_for_vars(ctx, node, key_bind, val_bind) do
    vars = ctx.vars
    vars = Map.put(vars, node.val_var, val_bind)

    vars =
      if node.key_var do
        Map.put(vars, node.key_var, key_bind)
      else
        vars
      end

    %{ctx | vars: vars}
  end

  defp eval_for_item(node, ctx) do
    if node.is_object do
      {eval_expr(node.key_expr, ctx), eval_expr(node.value_expr, ctx)}
    else
      eval_expr(node.value_expr, ctx)
    end
  end

  # --- Nested map access ---

  defp get_nested(value, []), do: {:ok, value}

  defp get_nested(map, [key | rest]) when is_map(map) do
    case Map.fetch(map, key) do
      {:ok, value} -> get_nested(value, rest)
      :error -> :error
    end
  end

  defp get_nested(_, _), do: :error
end

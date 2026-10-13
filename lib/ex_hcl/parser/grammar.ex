defmodule ExHcl.Parser.Grammar do
  @moduledoc """
  Recursive descent parser for HCL2 token streams with Pratt
  (precedence climbing) expression parsing.

  Takes a raw HCL string, tokenizes it via `ExHcl.Parser.Lexer`, strips
  newlines and comments, then builds the document tree using pattern
  matching on token lists.
  """

  alias ExHcl.{Document, Block, Attr, Literal}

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

  alias ExHcl.Parser.{Lexer, CommentAttacher}

  @doc """
  Parse the contents of a template string (the `${}` interpolations)
  into a list of parts suitable for `%TemplateExpr{}`.

  Returns `{:ok, parts}` or `{:error, reason}`.
  """
  @spec parse_template(String.t()) :: {:ok, [String.t() | ExHcl.expr()]} | {:error, term()}
  def parse_template(raw), do: parse_template_parts(raw)

  @doc """
  Parse an HCL string into a `%Document{}`.

  Returns `{:ok, %Document{}}` or `{:error, reason}`.

  ## Examples

      iex> {:ok, doc} = ExHcl.Parser.Grammar.parse(~s(x = 1))
      iex> [attr] = doc.body
      iex> attr.name
      "x"

  """
  @spec parse(String.t()) :: {:ok, Document.t()} | {:error, term()}
  def parse(input) when is_binary(input) do
    case Lexer.tokenize(input) do
      {:ok, tokens, "", _, _, _} ->
        comments =
          tokens
          |> Enum.filter(fn {type, _, _} -> type in [:comment, :block_comment] end)
          |> Enum.map(fn {_type, line, text} -> {line, text} end)

        blank_lines = detect_blank_lines(tokens)

        parse_tokens =
          tokens
          |> Enum.reject(fn {type, _, _} -> type in [:newline, :comment, :block_comment] end)

        case parse_body(parse_tokens, [], 0) do
          {:ok, body, []} ->
            body = Enum.reverse(body)

            body =
              if comments == [] do
                body
              else
                CommentAttacher.attach(body, comments, blank_lines)
              end

            {:ok, %Document{body: body}}

          {:ok, _body, remaining} ->
            {:error, {:unexpected_tokens, remaining}}

          {:error, _} = err ->
            err
        end

      {:error, reason, _, _, _, _} ->
        {:error, {:lexer_error, reason}}
    end
  end

  # Detect lines that are blank (contain only whitespace/newlines).
  @spec detect_blank_lines([{atom(), pos_integer(), term()}]) :: MapSet.t()
  defp detect_blank_lines(tokens) do
    by_line =
      tokens
      |> Enum.group_by(fn {_type, line, _} -> line end)

    by_line
    |> Enum.filter(fn {_line, line_tokens} ->
      Enum.all?(line_tokens, fn {type, _, _} ->
        type in [:newline, :comment, :block_comment]
      end) and
        Enum.any?(line_tokens, fn {type, _, _} -> type == :newline end) and
        not Enum.any?(line_tokens, fn {type, _, _} ->
          type in [:comment, :block_comment]
        end)
    end)
    |> Enum.map(fn {line, _} -> line end)
    |> MapSet.new()
  end

  # ---------------------------------------------------------------------------
  # Body — sequence of attributes and blocks until end or `}`
  # ---------------------------------------------------------------------------

  defp parse_body([], acc, _depth), do: {:ok, acc, []}

  defp parse_body([{:rbrace, _, _} | _] = tokens, acc, _depth), do: {:ok, acc, tokens}

  defp parse_body(tokens, acc, depth) do
    if depth > ExHcl.Limits.max_nesting_depth() do
      {:error, {:max_nesting_depth_exceeded, ExHcl.Limits.max_nesting_depth()}}
    else
      do_parse_body(tokens, acc, depth)
    end
  end

  defp do_parse_body([{:identifier, line, name}, {:assign, _, _} | rest], acc, depth) do
    case parse_expression(rest) do
      {:ok, expr, rest2} ->
        attr = %Attr{name: name, expr: expr, meta: %{line: line}}
        parse_body(rest2, [attr | acc], depth)

      {:error, _} = err ->
        err
    end
  end

  defp do_parse_body([{:identifier, line, name} | rest], acc, depth) do
    case parse_block(name, line, rest, depth) do
      {:ok, block, rest2} ->
        parse_body(rest2, [block | acc], depth)

      {:error, _} = err ->
        err
    end
  end

  defp do_parse_body([unexpected | _], _acc, _depth) do
    {:error, {:unexpected_token, unexpected}}
  end

  # ---------------------------------------------------------------------------
  # Block — identifier string* { body }
  # ---------------------------------------------------------------------------

  defp parse_block(type, line, tokens, depth) do
    {labels, rest} = collect_labels(tokens, [])

    case rest do
      [{:lbrace, _, _} | rest2] ->
        case parse_body(rest2, [], depth + 1) do
          {:ok, body, [{:rbrace, _, _} | rest3]} ->
            block = %Block{
              type: type,
              labels: Enum.reverse(labels),
              body: Enum.reverse(body),
              meta: %{line: line}
            }

            {:ok, block, rest3}

          {:ok, _body, _} ->
            {:error, {:missing_closing_brace, type, line}}

          {:error, _} = err ->
            err
        end

      _ ->
        {:error, {:expected_lbrace, type, line}}
    end
  end

  defp collect_labels([{:string, _, value} | rest], acc), do: collect_labels(rest, [value | acc])
  defp collect_labels(tokens, acc), do: {acc, tokens}

  # ---------------------------------------------------------------------------
  # Expression entry point
  # ---------------------------------------------------------------------------

  defp parse_expression(tokens, expr_depth \\ 0) do
    if expr_depth > ExHcl.Limits.max_expr_depth() do
      {:error, {:max_expr_depth_exceeded, ExHcl.Limits.max_expr_depth()}}
    else
      parse_expr(tokens, 0, expr_depth)
    end
  end

  # ---------------------------------------------------------------------------
  # Pratt parser — precedence climbing
  # ---------------------------------------------------------------------------

  # Binary operator precedence table
  defp binary_op_prec(:or_op), do: {1, :or}
  defp binary_op_prec(:and_op), do: {2, :and}
  defp binary_op_prec(:eq), do: {3, :eq}
  defp binary_op_prec(:neq), do: {3, :neq}
  defp binary_op_prec(:lt), do: {4, :lt}
  defp binary_op_prec(:gt), do: {4, :gt}
  defp binary_op_prec(:lte), do: {4, :lte}
  defp binary_op_prec(:gte), do: {4, :gte}
  defp binary_op_prec(:plus), do: {5, :add}
  defp binary_op_prec(:minus), do: {5, :subtract}
  defp binary_op_prec(:star), do: {6, :multiply}
  defp binary_op_prec(:slash), do: {6, :divide}
  defp binary_op_prec(:percent), do: {6, :modulo}
  defp binary_op_prec(_), do: nil

  defp parse_expr(tokens, min_prec, expr_depth) do
    case parse_unary(tokens, expr_depth) do
      {:ok, left, rest} ->
        parse_expr_loop(left, rest, min_prec, expr_depth)

      {:error, _} = err ->
        err
    end
  end

  defp parse_expr_loop(left, [{token_type, _, _} | _] = tokens, min_prec, expr_depth) do
    case binary_op_prec(token_type) do
      {prec, op} when prec >= min_prec ->
        [{_, _, _} | rest] = tokens

        case parse_expr(rest, prec + 1, expr_depth) do
          {:ok, right, rest2} ->
            node = %BinaryOp{op: op, left: left, right: right}
            parse_expr_loop(node, rest2, min_prec, expr_depth)

          {:error, _} = err ->
            err
        end

      _ ->
        maybe_parse_ternary(left, tokens, min_prec, expr_depth)
    end
  end

  defp parse_expr_loop(left, tokens, _min_prec, _expr_depth), do: {:ok, left, tokens}

  defp maybe_parse_ternary(left, [{:question, _, _} | rest], 0, expr_depth) do
    case parse_expr(rest, 0, expr_depth) do
      {:ok, true_expr, [{:colon, _, _} | rest2]} ->
        case parse_expr(rest2, 0, expr_depth) do
          {:ok, false_expr, rest3} ->
            node = %Conditional{condition: left, true_expr: true_expr, false_expr: false_expr}
            {:ok, node, rest3}

          {:error, _} = err ->
            err
        end

      {:ok, _, _} ->
        {:error, :expected_colon_in_ternary}

      {:error, _} = err ->
        err
    end
  end

  defp maybe_parse_ternary(left, tokens, _min_prec, _expr_depth), do: {:ok, left, tokens}

  # ---------------------------------------------------------------------------
  # Unary
  # ---------------------------------------------------------------------------

  defp parse_unary([{:minus, _, _} | rest], expr_depth) do
    case parse_unary(rest, expr_depth) do
      {:ok, operand, rest2} ->
        {:ok, %UnaryOp{op: :negate, operand: operand}, rest2}

      {:error, _} = err ->
        err
    end
  end

  defp parse_unary([{:not_op, _, _} | rest], expr_depth) do
    case parse_unary(rest, expr_depth) do
      {:ok, operand, rest2} ->
        {:ok, %UnaryOp{op: :not, operand: operand}, rest2}

      {:error, _} = err ->
        err
    end
  end

  defp parse_unary(tokens, expr_depth) do
    case parse_primary(tokens, expr_depth) do
      {:ok, expr, rest} ->
        parse_postfix(expr, rest, expr_depth)

      {:error, _} = err ->
        err
    end
  end

  # ---------------------------------------------------------------------------
  # Primary
  # ---------------------------------------------------------------------------

  defp parse_primary([{:string, _, value} | rest], _expr_depth) do
    {:ok, %Literal{value: value, raw: ~s("#{value}")}, rest}
  end

  defp parse_primary([{:template_string, _, raw_content} | rest], _expr_depth) do
    case parse_template_parts(raw_content) do
      {:ok, parts} ->
        {:ok, %TemplateExpr{parts: parts}, rest}

      {:error, _} = err ->
        err
    end
  end

  defp parse_primary([{:number, _, value} | rest], _expr_depth) do
    raw =
      cond do
        is_integer(value) -> Integer.to_string(value)
        is_float(value) -> Float.to_string(value)
      end

    {:ok, %Literal{value: value, raw: raw}, rest}
  end

  defp parse_primary([{:bool, _, value} | rest], _expr_depth) do
    {:ok, %Literal{value: value, raw: to_string(value)}, rest}
  end

  defp parse_primary([{:null, _, _} | rest], _expr_depth) do
    {:ok, %Literal{value: nil, raw: "null"}, rest}
  end

  defp parse_primary([{:heredoc, _, %{content: content}} | rest], _expr_depth) do
    {:ok, %Literal{value: content, raw: content}, rest}
  end

  # Identifier followed by ( → function call
  defp parse_primary([{:identifier, _, name}, {:lparen, _, _} | rest], expr_depth) do
    parse_func_args(rest, name, [], expr_depth)
  end

  # Bare identifier → VarAccess
  defp parse_primary([{:identifier, _, name} | rest], _expr_depth) do
    {:ok, %VarAccess{name: name, keys: []}, rest}
  end

  # Parenthesized expression — increments depth
  defp parse_primary([{:lparen, _, _} | rest], expr_depth) do
    case parse_expression(rest, expr_depth + 1) do
      {:ok, expr, [{:rparen, _, _} | rest2]} ->
        {:ok, expr, rest2}

      {:ok, _, _} ->
        {:error, :expected_rparen}

      {:error, _} = err ->
        err
    end
  end

  # [ ... ] — list or for-tuple
  defp parse_primary([{:lbracket, _, _}, {:identifier, _, "for"} | rest], _expr_depth) do
    parse_for_tuple(rest)
  end

  defp parse_primary([{:lbracket, _, _} | rest], _expr_depth) do
    case parse_list(rest, []) do
      {:ok, items, rest2} ->
        {:ok, %Literal{value: items, raw: "[]"}, rest2}

      {:error, _} = err ->
        err
    end
  end

  # { ... } — object or for-object
  defp parse_primary([{:lbrace, _, _}, {:identifier, _, "for"} | rest], _expr_depth) do
    parse_for_object(rest)
  end

  defp parse_primary([{:lbrace, _, _} | rest], _expr_depth) do
    case parse_object(rest, %{}) do
      {:ok, map, rest2} ->
        {:ok, %Literal{value: map, raw: "{}"}, rest2}

      {:error, _} = err ->
        err
    end
  end

  defp parse_primary([unexpected | _], _expr_depth) do
    {:error, {:unexpected_expression, unexpected}}
  end

  defp parse_primary([], _expr_depth) do
    {:error, :unexpected_end}
  end

  # ---------------------------------------------------------------------------
  # Postfix — dot access, index, splat
  # ---------------------------------------------------------------------------

  defp parse_postfix(expr, [{:dot, _, _}, {:identifier, _, key} | rest], expr_depth) do
    parse_postfix(%GetAttr{expr: expr, key: key}, rest, expr_depth)
  end

  # Splat: expr[*]
  defp parse_postfix(
         expr,
         [{:lbracket, _, _}, {:star, _, _}, {:rbracket, _, _} | rest],
         expr_depth
       ) do
    # After [*], collect optional .key postfix chain to build `each`
    {each, rest2} = collect_splat_each(rest, nil)
    parse_postfix(%Splat{expr: expr, type: :attr, each: each}, rest2, expr_depth)
  end

  # Index: expr[index_expr]
  defp parse_postfix(expr, [{:lbracket, _, _} | rest], expr_depth) do
    case parse_expression(rest, expr_depth + 1) do
      {:ok, index_expr, [{:rbracket, _, _} | rest2]} ->
        parse_postfix(%Index{expr: expr, index: index_expr}, rest2, expr_depth)

      {:ok, _, _} ->
        {:error, :expected_rbracket}

      {:error, _} = err ->
        err
    end
  end

  defp parse_postfix(expr, tokens, _expr_depth), do: {:ok, expr, tokens}

  # Collect .key chain after [*] for Splat.each
  defp collect_splat_each([{:dot, _, _}, {:identifier, _, key} | rest], nil) do
    collect_splat_each(rest, key)
  end

  defp collect_splat_each(tokens, each), do: {each, tokens}

  # ---------------------------------------------------------------------------
  # Function call arguments
  # ---------------------------------------------------------------------------

  defp parse_func_args([{:rparen, _, _} | rest], name, acc, _expr_depth) do
    {:ok, %FuncCall{name: name, args: Enum.reverse(acc), expand_final: false}, rest}
  end

  defp parse_func_args([{:ellipsis, _, _}, {:rparen, _, _} | rest], name, acc, _expr_depth) do
    {:ok, %FuncCall{name: name, args: Enum.reverse(acc), expand_final: true}, rest}
  end

  defp parse_func_args(tokens, name, acc, expr_depth) do
    case parse_expression(tokens, expr_depth) do
      {:ok, arg, [{:comma, _, _} | rest2]} ->
        parse_func_args(rest2, name, [arg | acc], expr_depth)

      {:ok, arg, [{:ellipsis, _, _}, {:rparen, _, _} | rest2]} ->
        {:ok, %FuncCall{name: name, args: Enum.reverse([arg | acc]), expand_final: true}, rest2}

      {:ok, arg, [{:rparen, _, _} | rest2]} ->
        {:ok, %FuncCall{name: name, args: Enum.reverse([arg | acc]), expand_final: false}, rest2}

      {:ok, _, _} ->
        {:error, :expected_rparen_or_comma_in_func_call}

      {:error, _} = err ->
        err
    end
  end

  # ---------------------------------------------------------------------------
  # For expressions
  # ---------------------------------------------------------------------------

  # [for v in collection : value_expr]
  # [for v in collection : value_expr if condition]
  # [for k, v in collection : value_expr]
  defp parse_for_tuple(tokens) do
    case parse_for_vars_and_collection(tokens) do
      {:ok, key_var, val_var, collection, rest} ->
        case rest do
          [{:colon, _, _} | rest2] ->
            case parse_expression(rest2) do
              {:ok, value_expr, rest3} ->
                {condition, rest4} = parse_optional_for_if(rest3)

                case rest4 do
                  [{:rbracket, _, _} | rest5] ->
                    {:ok,
                     %ForExpr{
                       key_var: key_var,
                       val_var: val_var,
                       collection: collection,
                       value_expr: value_expr,
                       condition: condition,
                       is_object: false
                     }, rest5}

                  _ ->
                    {:error, :expected_rbracket_in_for}
                end

              {:error, _} = err ->
                err
            end

          _ ->
            {:error, :expected_colon_in_for}
        end

      {:error, _} = err ->
        err
    end
  end

  # {for k, v in collection : key_expr => value_expr}
  defp parse_for_object(tokens) do
    case parse_for_vars_and_collection(tokens) do
      {:ok, key_var, val_var, collection, rest} ->
        case rest do
          [{:colon, _, _} | rest2] ->
            case parse_expression(rest2) do
              {:ok, key_expr, [{:fat_arrow, _, _} | rest3]} ->
                case parse_expression(rest3) do
                  {:ok, value_expr, rest4} ->
                    {condition, rest5} = parse_optional_for_if(rest4)

                    case rest5 do
                      [{:rbrace, _, _} | rest6] ->
                        {:ok,
                         %ForExpr{
                           key_var: key_var,
                           val_var: val_var,
                           collection: collection,
                           key_expr: key_expr,
                           value_expr: value_expr,
                           condition: condition,
                           is_object: true
                         }, rest6}

                      _ ->
                        {:error, :expected_rbrace_in_for}
                    end

                  {:error, _} = err ->
                    err
                end

              {:ok, _, _} ->
                {:error, :expected_fat_arrow_in_for_object}

              {:error, _} = err ->
                err
            end

          _ ->
            {:error, :expected_colon_in_for}
        end

      {:error, _} = err ->
        err
    end
  end

  # Parse: v in collection  OR  k, v in collection
  defp parse_for_vars_and_collection([
         {:identifier, _, var1},
         {:comma, _, _},
         {:identifier, _, var2},
         {:identifier, _, "in"} | rest
       ]) do
    case parse_expression(rest) do
      {:ok, collection, rest2} ->
        {:ok, var1, var2, collection, rest2}

      {:error, _} = err ->
        err
    end
  end

  defp parse_for_vars_and_collection([{:identifier, _, var1}, {:identifier, _, "in"} | rest]) do
    case parse_expression(rest) do
      {:ok, collection, rest2} ->
        {:ok, nil, var1, collection, rest2}

      {:error, _} = err ->
        err
    end
  end

  defp parse_for_vars_and_collection(_tokens) do
    {:error, :invalid_for_expression}
  end

  defp parse_optional_for_if([{:identifier, _, "if"} | rest]) do
    case parse_expression(rest) do
      {:ok, condition, rest2} -> {condition, rest2}
      _ -> {nil, rest}
    end
  end

  defp parse_optional_for_if(tokens), do: {nil, tokens}

  # ---------------------------------------------------------------------------
  # Template string parsing
  # ---------------------------------------------------------------------------

  defp parse_template_parts(raw) do
    # Split on ${...} interpolations
    # We use a regex to find all ${...} sequences and split around them
    parts = split_template(raw)

    parts
    |> Enum.reduce_while({:ok, []}, fn
      {:string, s}, {:ok, acc} ->
        {:cont, {:ok, [s | acc]}}

      {:expr, expr_str}, {:ok, acc} ->
        case Lexer.tokenize(expr_str) do
          {:ok, tokens, "", _, _, _} ->
            expr_tokens =
              tokens
              |> Enum.reject(fn {type, _, _} -> type in [:newline, :comment, :block_comment] end)

            case parse_expression(expr_tokens) do
              {:ok, expr, []} ->
                {:cont, {:ok, [expr | acc]}}

              {:ok, _, remaining} ->
                {:halt, {:error, {:unexpected_tokens_in_template, remaining}}}

              {:error, _} = err ->
                {:halt, err}
            end

          {:error, reason, _, _, _, _} ->
            {:halt, {:error, {:lexer_error_in_template, reason}}}
        end
    end)
    |> case do
      {:ok, parts} -> {:ok, Enum.reverse(parts)}
      {:error, _} = err -> err
    end
  end

  defp split_template(raw) do
    # Walk the string character by character, counting braces to handle
    # nested `}` inside `${}` interpolations (e.g. `${func({key = val})}`).
    split_template(raw, [], [])
  end

  defp split_template("", parts, buf) do
    case IO.iodata_to_binary(Enum.reverse(buf)) do
      "" -> Enum.reverse(parts)
      s -> Enum.reverse([{:string, s} | parts])
    end
  end

  defp split_template("${" <> rest, parts, buf) do
    # Flush any accumulated literal text
    parts =
      case IO.iodata_to_binary(Enum.reverse(buf)) do
        "" -> parts
        s -> [{:string, s} | parts]
      end

    # Scan forward counting braces (starting at depth 1 for the opening `{`)
    case scan_interpolation(rest, 1, []) do
      {:ok, expr_str, rest2} ->
        split_template(rest2, [{:expr, expr_str} | parts], [])

      :error ->
        # Malformed interpolation — treat `${` as literal text
        split_template(rest, parts, ["{$" | buf])
    end
  end

  defp split_template(<<c::utf8, rest::binary>>, parts, buf) do
    split_template(rest, parts, [<<c::utf8>> | buf])
  end

  # Scan until brace depth reaches 0, returning the expression content.
  defp scan_interpolation("", _depth, _acc), do: :error

  defp scan_interpolation("}" <> rest, 1, acc) do
    {:ok, IO.iodata_to_binary(Enum.reverse(acc)), rest}
  end

  defp scan_interpolation("}" <> rest, depth, acc) do
    scan_interpolation(rest, depth - 1, ["}" | acc])
  end

  defp scan_interpolation("{" <> rest, depth, acc) do
    if depth >= ExHcl.Limits.max_template_depth() do
      :error
    else
      scan_interpolation(rest, depth + 1, ["{" | acc])
    end
  end

  defp scan_interpolation(<<c::utf8, rest::binary>>, depth, acc) do
    scan_interpolation(rest, depth, [<<c::utf8>> | acc])
  end

  # ---------------------------------------------------------------------------
  # Object { key = value, ... }
  # ---------------------------------------------------------------------------

  defp parse_object([{:rbrace, _, _} | rest], acc), do: {:ok, acc, rest}

  defp parse_object([{key_type, _, key}, {:assign, _, _} | rest], acc)
       when key_type in [:identifier, :string] do
    case parse_expression(rest) do
      {:ok, value, rest2} ->
        rest2 = skip_comma(rest2)
        parse_object(rest2, Map.put(acc, key, value))

      {:error, _} = err ->
        err
    end
  end

  defp parse_object([unexpected | _], _acc) do
    {:error, {:unexpected_object_token, unexpected}}
  end

  defp parse_object([], _acc), do: {:error, :unterminated_object}

  # ---------------------------------------------------------------------------
  # List [ value, ... ]
  # ---------------------------------------------------------------------------

  defp parse_list([{:rbracket, _, _} | rest], acc) do
    {:ok, Enum.reverse(acc), rest}
  end

  defp parse_list(tokens, acc) do
    case parse_expression(tokens) do
      {:ok, value, rest} ->
        rest = skip_comma(rest)
        parse_list(rest, [value | acc])

      {:error, _} = err ->
        err
    end
  end

  # ---------------------------------------------------------------------------
  # Helpers
  # ---------------------------------------------------------------------------

  defp skip_comma([{:comma, _, _} | rest]), do: rest
  defp skip_comma(tokens), do: tokens
end

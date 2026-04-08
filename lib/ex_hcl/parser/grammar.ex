defmodule ExHcl.Parser.Grammar do
  @moduledoc """
  Recursive descent parser for HCL2 token streams.

  Takes a raw HCL string, tokenizes it via `ExHcl.Parser.Lexer`, strips
  newlines and comments, then builds the document tree using pattern
  matching on token lists.

  This is NOT a NimbleParsec parser — it operates on the token list
  produced by the lexer.
  """

  alias ExHcl.{Document, Block, Attr, Literal}
  alias ExHcl.Parser.{Lexer, CommentAttacher}

  @doc """
  Parse an HCL string into a `%Document{}`.

  Returns `{:ok, %Document{}}` or `{:error, reason}`.
  """
  @spec parse(String.t()) :: {:ok, Document.t()} | {:error, term()}
  def parse(input) when is_binary(input) do
    case Lexer.tokenize(input) do
      {:ok, tokens, "", _, _, _} ->
        # Collect comments with their line numbers
        comments =
          tokens
          |> Enum.filter(fn {type, _, _} -> type in [:comment, :block_comment] end)
          |> Enum.map(fn {_type, line, text} -> {line, text} end)

        # Track blank lines: a line that has only a newline token and no
        # other non-comment, non-newline tokens on it
        blank_lines = detect_blank_lines(tokens)

        # Strip comments and newlines for parsing (existing behaviour)
        parse_tokens =
          tokens
          |> Enum.reject(fn {type, _, _} -> type in [:newline, :comment, :block_comment] end)

        case parse_body(parse_tokens, []) do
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
  # A line is blank if it has a newline token but no other meaningful
  # tokens on that line.
  @spec detect_blank_lines([{atom(), pos_integer(), term()}]) :: MapSet.t()
  defp detect_blank_lines(tokens) do
    # Group tokens by line
    by_line =
      tokens
      |> Enum.group_by(fn {_type, line, _} -> line end)

    by_line
    |> Enum.filter(fn {_line, line_tokens} ->
      Enum.all?(line_tokens, fn {type, _, _} ->
        type in [:newline, :comment, :block_comment]
      end)
      and Enum.any?(line_tokens, fn {type, _, _} -> type == :newline end)
      and not Enum.any?(line_tokens, fn {type, _, _} ->
        type in [:comment, :block_comment]
      end)
    end)
    |> Enum.map(fn {line, _} -> line end)
    |> MapSet.new()
  end

  # ---------------------------------------------------------------------------
  # Body — sequence of attributes and blocks until end or `}`
  # ---------------------------------------------------------------------------

  defp parse_body([], acc), do: {:ok, acc, []}

  defp parse_body([{:rbrace, _, _} | _] = tokens, acc), do: {:ok, acc, tokens}

  defp parse_body([{:identifier, line, name}, {:assign, _, _} | rest], acc) do
    case parse_expression(rest) do
      {:ok, expr, rest2} ->
        attr = %Attr{name: name, expr: expr, meta: %{line: line}}
        parse_body(rest2, [attr | acc])

      {:error, _} = err ->
        err
    end
  end

  defp parse_body([{:identifier, line, name} | rest], acc) do
    case parse_block(name, line, rest) do
      {:ok, block, rest2} ->
        parse_body(rest2, [block | acc])

      {:error, _} = err ->
        err
    end
  end

  defp parse_body([unexpected | _], _acc) do
    {:error, {:unexpected_token, unexpected}}
  end

  # ---------------------------------------------------------------------------
  # Block — identifier string* { body }
  # ---------------------------------------------------------------------------

  defp parse_block(type, line, tokens) do
    {labels, rest} = collect_labels(tokens, [])

    case rest do
      [{:lbrace, _, _} | rest2] ->
        case parse_body(rest2, []) do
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
  # Expressions (literals only for now — Task 8 adds full expressions)
  # ---------------------------------------------------------------------------

  defp parse_expression([{:string, _, value} | rest]) do
    {:ok, %Literal{value: value, raw: ~s("#{value}")}, rest}
  end

  defp parse_expression([{:number, _, value} | rest]) do
    raw =
      cond do
        is_integer(value) -> Integer.to_string(value)
        is_float(value) -> Float.to_string(value)
      end

    {:ok, %Literal{value: value, raw: raw}, rest}
  end

  defp parse_expression([{:bool, _, value} | rest]) do
    {:ok, %Literal{value: value, raw: to_string(value)}, rest}
  end

  defp parse_expression([{:null, _, _} | rest]) do
    {:ok, %Literal{value: nil, raw: "null"}, rest}
  end

  defp parse_expression([{:identifier, _, name} | rest]) do
    {:ok, %Literal{value: name, raw: name}, rest}
  end

  defp parse_expression([{:lbrace, _, _} | rest]) do
    case parse_object(rest, %{}) do
      {:ok, map, rest2} ->
        {:ok, %Literal{value: map, raw: "{}"}, rest2}

      {:error, _} = err ->
        err
    end
  end

  defp parse_expression([{:lbracket, _, _} | rest]) do
    case parse_list(rest, []) do
      {:ok, items, rest2} ->
        {:ok, %Literal{value: items, raw: "[]"}, rest2}

      {:error, _} = err ->
        err
    end
  end

  defp parse_expression([unexpected | _]) do
    {:error, {:unexpected_expression, unexpected}}
  end

  defp parse_expression([]) do
    {:error, :unexpected_end}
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

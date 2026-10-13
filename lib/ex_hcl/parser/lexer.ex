defmodule ExHcl.Parser.Lexer do
  @moduledoc """
  NimbleParsec tokenizer for HCL2.

  Produces a flat list of 3-element token tuples:

      {type, line, value}

  where `type` is an atom, `line` is the 1-based line number, and
  `value` carries the semantic payload (string, number, boolean, nil,
  or an operator/punctuation atom).

  Whitespace (spaces and tabs) is consumed but not emitted.
  Newlines are emitted as `{:newline, line, "\\n"}` because they are
  significant in HCL grammar.
  """

  import NimbleParsec

  # ---------------------------------------------------------------------------
  # Helpers
  # ---------------------------------------------------------------------------

  # Horizontal whitespace — consumed, never emitted
  hspace = ascii_char([?\s, ?\t]) |> times(min: 1) |> ignore()

  # Newline — emitted
  newline =
    string("\n")
    |> post_traverse(:emit_newline)

  # ---------------------------------------------------------------------------
  # Comments
  # ---------------------------------------------------------------------------

  line_comment =
    choice([string("#"), string("//")])
    |> repeat(lookahead_not(ascii_char([?\n])) |> utf8_char([]))
    |> reduce({List, :to_string, []})
    |> post_traverse(:emit_comment)

  block_comment =
    string("/*")
    |> repeat(lookahead_not(string("*/")) |> utf8_char([]))
    |> string("*/")
    |> reduce({List, :to_string, []})
    |> post_traverse(:emit_block_comment)

  # ---------------------------------------------------------------------------
  # Strings
  # ---------------------------------------------------------------------------

  escape_sequence =
    ignore(string("\\"))
    |> choice([
      string("n") |> replace(?\n),
      string("t") |> replace(?\t),
      string("r") |> replace(?\r),
      string("\\") |> replace(?\\),
      string("\"") |> replace(?")
    ])

  string_content =
    repeat(
      choice([
        escape_sequence,
        lookahead_not(ascii_char([?", ?\\])) |> utf8_char([])
      ])
    )

  quoted_string =
    ignore(string("\""))
    |> concat(string_content)
    |> ignore(string("\""))
    |> reduce({List, :to_string, []})
    |> post_traverse(:emit_string)

  # ---------------------------------------------------------------------------
  # Numbers
  # ---------------------------------------------------------------------------

  # Integer or float digits — we'll parse the text and coerce in post_traverse
  digits = ascii_string([?0..?9], min: 1)

  number =
    concat(digits, optional(string(".") |> concat(digits)))
    |> optional(
      ascii_char([?e, ?E])
      |> optional(ascii_char([?+, ?-]))
      |> concat(digits)
    )
    |> reduce({List, :to_string, []})
    |> post_traverse(:emit_number)

  # ---------------------------------------------------------------------------
  # Identifiers / Keywords
  # ---------------------------------------------------------------------------

  identifier =
    ascii_char([?a..?z, ?A..?Z, ?_])
    |> repeat(ascii_char([?a..?z, ?A..?Z, ?0..?9, ?_, ?-]))
    |> reduce({List, :to_string, []})
    |> post_traverse(:emit_identifier)

  # ---------------------------------------------------------------------------
  # Heredocs
  # ---------------------------------------------------------------------------

  # Match the heredoc opening: <<-MARKER\n or <<MARKER\n
  # The post_traverse callback manually scans for the closing marker.
  heredoc_open =
    string("<<")
    |> optional(string("-"))
    |> concat(ascii_string([?A..?Z, ?a..?z, ?0..?9, ?_], min: 1))
    |> string("\n")
    |> post_traverse(:emit_heredoc)

  # ---------------------------------------------------------------------------
  # Operators — multi-char first
  # ---------------------------------------------------------------------------

  multi_op =
    choice([
      string("==") |> replace(:eq),
      string("!=") |> replace(:neq),
      string("<=") |> replace(:lte),
      string(">=") |> replace(:gte),
      string("&&") |> replace(:and_op),
      string("||") |> replace(:or_op),
      string("=>") |> replace(:fat_arrow),
      string("...") |> replace(:ellipsis)
    ])
    |> post_traverse(:emit_operator)

  single_op =
    choice([
      string("{") |> replace(:lbrace),
      string("}") |> replace(:rbrace),
      string("[") |> replace(:lbracket),
      string("]") |> replace(:rbracket),
      string("(") |> replace(:lparen),
      string(")") |> replace(:rparen),
      string("=") |> replace(:assign),
      string("+") |> replace(:plus),
      string("-") |> replace(:minus),
      string("*") |> replace(:star),
      string("/") |> replace(:slash),
      string("%") |> replace(:percent),
      string("<") |> replace(:lt),
      string(">") |> replace(:gt),
      string("!") |> replace(:not_op),
      string(".") |> replace(:dot),
      string(",") |> replace(:comma),
      string(":") |> replace(:colon),
      string("?") |> replace(:question)
    ])
    |> post_traverse(:emit_operator)

  # ---------------------------------------------------------------------------
  # Top-level token combinator — order matters
  # ---------------------------------------------------------------------------

  token =
    choice([
      hspace,
      newline,
      block_comment,
      line_comment,
      quoted_string,
      number,
      heredoc_open,
      multi_op,
      identifier,
      single_op
    ])

  defparsec(:tokenize, repeat(token) |> eos())

  # ---------------------------------------------------------------------------
  # Post-traverse callbacks
  # ---------------------------------------------------------------------------

  defp emit_newline(rest, _results, context, {line, _}, _byte_offset) do
    {rest, [{:newline, line, "\n"}], context}
  end

  defp emit_comment(rest, [text], context, {line, _}, _byte_offset) do
    {rest, [{:comment, line, text}], context}
  end

  defp emit_block_comment(rest, [text], context, {line, _}, _byte_offset) do
    {rest, [{:block_comment, line, text}], context}
  end

  defp emit_string(rest, [text], context, {line, _}, _byte_offset) do
    if String.contains?(text, "${") do
      {rest, [{:template_string, line, text}], context}
    else
      {rest, [{:string, line, text}], context}
    end
  end

  defp emit_number(rest, [text], context, {line, _}, _byte_offset) do
    value = parse_number(text)
    {rest, [{:number, line, value}], context}
  end

  defp parse_number(text) do
    cond do
      String.contains?(text, "e") or String.contains?(text, "E") ->
        # Scientific notation — always float
        # Ensure there's a dot so Elixir's Float.parse handles it
        normalized =
          if String.contains?(text, ".") do
            text
          else
            String.replace(text, ~r/[eE]/, ".0e", global: false)
          end

        {f, ""} = Float.parse(normalized)
        f

      String.contains?(text, ".") ->
        {f, ""} = Float.parse(text)
        f

      true ->
        {i, ""} = Integer.parse(text)
        i
    end
  end

  defp emit_identifier(rest, [name], context, {line, _}, _byte_offset) do
    token =
      case name do
        "true" -> {:bool, line, true}
        "false" -> {:bool, line, false}
        "null" -> {:null, line, nil}
        _ -> {:identifier, line, name}
      end

    {rest, [token], context}
  end

  defp emit_operator(rest, [op], context, {line, _}, _byte_offset) do
    {rest, [{op, line, to_string(op)}], context}
  end

  # Heredoc post_traverse — results come in reverse order from NimbleParsec.
  # For <<EOT\n  -> ["\n", "EOT", "<<"]
  # For <<-EOT\n -> ["\n", "EOT", "-", "<<"]
  defp emit_heredoc(rest, results, context, {line, _}, _byte_offset) do
    # Results are reversed: ["\n", marker, maybe("-"), "<<"]
    results_reversed = Enum.reverse(results)
    # results_reversed: ["<<", maybe("-"), marker, "\n"]

    {indent_mode, marker} =
      case results_reversed do
        ["<<", "-", marker, "\n"] -> {:strip, marker}
        ["<<", marker, "\n"] -> {:standard, marker}
      end

    case scan_heredoc_body(rest, marker, indent_mode) do
      {:ok, content, remaining} ->
        token = {:heredoc, line, %{marker: marker, content: content, indent: indent_mode}}
        {remaining, [token], context}

      :error ->
        {:error, "unterminated heredoc with marker #{marker}"}
    end
  end

  defp scan_heredoc_body(input, marker, indent_mode) do
    scan_heredoc_lines(input, marker, indent_mode, [], 0)
  end

  defp scan_heredoc_lines(input, marker, indent_mode, acc, byte_count) do
    max_bytes = ExHcl.Limits.max_heredoc_bytes()

    if byte_count > max_bytes do
      :error
    else
      # Try to match the closing marker at the start of this line
      case match_closing_marker(input, marker, indent_mode) do
        {:ok, remaining} ->
          content = acc |> Enum.reverse() |> IO.iodata_to_binary()

          content =
            if indent_mode == :strip do
              strip_heredoc_indent(content, marker, input)
            else
              content
            end

          {:ok, content, remaining}

        :no_match ->
          # Consume this line (up to and including the next \n)
          case consume_line(input) do
            {:ok, line_text, rest} ->
              scan_heredoc_lines(
                rest,
                marker,
                indent_mode,
                [line_text | acc],
                byte_count + byte_size(line_text)
              )

            :eof ->
              :error
          end
      end
    end
  end

  defp match_closing_marker(input, marker, indent_mode) do
    # For :strip mode, skip leading spaces/tabs before the marker
    stripped =
      if indent_mode == :strip do
        strip_leading_hspace(input)
      else
        input
      end

    marker_len = byte_size(marker)

    case stripped do
      <<^marker::binary-size(^marker_len), "\n", rest::binary>> ->
        {:ok, rest}

      <<^marker::binary-size(^marker_len)>> ->
        # Marker at end of input (no trailing newline)
        {:ok, ""}

      _ ->
        :no_match
    end
  end

  defp strip_leading_hspace(<<?\s, rest::binary>>), do: strip_leading_hspace(rest)
  defp strip_leading_hspace(<<?\t, rest::binary>>), do: strip_leading_hspace(rest)
  defp strip_leading_hspace(other), do: other

  defp consume_line(input) do
    case String.split(input, "\n", parts: 2) do
      [_line] ->
        # No newline found — this is the last line without a terminator
        :eof

      [line_text, rest] ->
        {:ok, line_text <> "\n", rest}
    end
  end

  defp strip_heredoc_indent(content, _marker, _original_input) do
    # For <<- heredocs, strip common leading whitespace based on
    # the indentation level of the closing marker (which we already
    # consumed). We use a simpler approach: find the minimum indentation
    # across all non-empty lines and strip that.
    lines = String.split(content, "\n", trim: false)

    # Find minimum indent of non-empty lines
    min_indent =
      lines
      |> Enum.reject(&(String.trim(&1) == ""))
      |> Enum.map(fn line ->
        String.length(line) - String.length(String.trim_leading(line))
      end)
      |> case do
        [] -> 0
        indents -> Enum.min(indents)
      end

    lines
    |> Enum.map(fn line ->
      if String.trim(line) == "" do
        line
      else
        String.slice(line, min_indent, String.length(line))
      end
    end)
    |> Enum.join("\n")
  end
end

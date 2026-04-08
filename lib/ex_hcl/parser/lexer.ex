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
    {rest, [{:string, line, text}], context}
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
end

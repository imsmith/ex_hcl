/**
 * tree-sitter grammar for HCL2
 *
 * Specification artifact for the ExHcl library.  This grammar is NOT a
 * runtime dependency — it is a canonical, testable definition of HCL2
 * syntax that serves as a reference and test oracle for the Elixir parser
 * in lib/ex_hcl/parser/.
 *
 * Coverage mirrors what the Elixir Pratt/recursive-descent parser handles:
 *   - Structural: config_file, body, attribute, block
 *   - Literals: numeric (int/float/scientific), string, bool, null, heredoc
 *   - Collections: tuple [], object {}
 *   - Expressions: variable, function call, index, get_attr, splat
 *   - Operations: 13 binary ops (correct precedence), unary - and !
 *   - Conditional (ternary): cond ? true_expr : false_expr
 *   - For expressions: [for ...] and {for ... => ...}
 *   - Templates: string interpolation ${expr}
 *   - Comments: # line, // line, /* block */
 *
 * Operator precedence (low → high, matching Elixir binary_op_prec/1):
 *   1  ||
 *   2  &&
 *   3  == !=
 *   4  < > <= >=
 *   5  + -
 *   6  * / %
 *   unary - !  (higher than any binary)
 *
 * References:
 *   https://github.com/hashicorp/hcl/blob/main/hclsyntax/spec.md
 */

module.exports = grammar({
  name: "hcl2",

  // -------------------------------------------------------------------------
  // Extras — whitespace and comments are valid everywhere between tokens
  // -------------------------------------------------------------------------
  extras: ($) => [
    /\s/,
    $.comment_line,
    $.comment_block,
  ],

  // -------------------------------------------------------------------------
  // Conflicts — the grammar is mostly unambiguous; declare any known ones here
  // -------------------------------------------------------------------------
  conflicts: ($) => [
    // object literal vs block body both start with `{` — resolved by context
    // (object only appears in expression position; block is a top-level form)
  ],

  // -------------------------------------------------------------------------
  // Word — the primary keyword token type (used for keyword highlighting)
  // -------------------------------------------------------------------------
  word: ($) => $.identifier,

  // =========================================================================
  // Rules
  // =========================================================================
  rules: {

    // -----------------------------------------------------------------------
    // Top-level
    // -----------------------------------------------------------------------

    config_file: ($) => optional($.body),

    body: ($) => repeat1(
      choice(
        $.attribute,
        $.block,
      )
    ),

    // -----------------------------------------------------------------------
    // Attribute:  identifier = expression
    // -----------------------------------------------------------------------

    attribute: ($) => seq(
      field("name", $.identifier),
      "=",
      field("value", $.expression),
    ),

    // -----------------------------------------------------------------------
    // Block:  identifier string_label* { body? }
    // -----------------------------------------------------------------------

    block: ($) => seq(
      field("type", $.identifier),
      repeat(field("label", $.string_lit)),
      "{",
      optional(field("body", $.body)),
      "}",
    ),

    // -----------------------------------------------------------------------
    // Expressions (precedence climbing — matches Pratt parser in grammar.ex)
    // -----------------------------------------------------------------------

    expression: ($) => choice(
      $.conditional_expr,
      $.binary_op,
      $.unary_op,
      $.postfix_expr,
    ),

    // Ternary conditional:  cond ? true_expr : false_expr
    // Right-associative, lowest precedence (below all binary ops)
    conditional_expr: ($) => prec.right(0, seq(
      field("condition",  $.expression),
      "?",
      field("true_expr",  $.expression),
      ":",
      field("false_expr", $.expression),
    )),

    // Binary operators — left-associative at each precedence level.
    // Precedence values match binary_op_prec/1 in the Elixir parser.
    binary_op: ($) => choice(
      // prec 1 — logical or
      prec.left(1,  seq(field("left", $.expression), "||",  field("right", $.expression))),
      // prec 2 — logical and
      prec.left(2,  seq(field("left", $.expression), "&&",  field("right", $.expression))),
      // prec 3 — equality
      prec.left(3,  seq(field("left", $.expression), "==",  field("right", $.expression))),
      prec.left(3,  seq(field("left", $.expression), "!=",  field("right", $.expression))),
      // prec 4 — relational
      prec.left(4,  seq(field("left", $.expression), "<",   field("right", $.expression))),
      prec.left(4,  seq(field("left", $.expression), ">",   field("right", $.expression))),
      prec.left(4,  seq(field("left", $.expression), "<=",  field("right", $.expression))),
      prec.left(4,  seq(field("left", $.expression), ">=",  field("right", $.expression))),
      // prec 5 — additive
      prec.left(5,  seq(field("left", $.expression), "+",   field("right", $.expression))),
      prec.left(5,  seq(field("left", $.expression), "-",   field("right", $.expression))),
      // prec 6 — multiplicative
      prec.left(6,  seq(field("left", $.expression), "*",   field("right", $.expression))),
      prec.left(6,  seq(field("left", $.expression), "/",   field("right", $.expression))),
      prec.left(6,  seq(field("left", $.expression), "%",   field("right", $.expression))),
    ),

    // Unary operators — higher precedence than any binary op
    unary_op: ($) => prec(7, choice(
      seq("-", $.expression),
      seq("!", $.expression),
    )),

    // -----------------------------------------------------------------------
    // Postfix expressions — primary + optional chain of .attr / [index] / [*]
    // -----------------------------------------------------------------------

    postfix_expr: ($) => choice(
      $.primary_expr,
      $.get_attr,
      $.index_expr,
      $.splat_expr,
    ),

    get_attr: ($) => prec.left(8, seq(
      field("expr", $.postfix_expr),
      ".",
      field("key",  $.identifier),
    )),

    index_expr: ($) => prec.left(8, seq(
      field("expr",  $.postfix_expr),
      "[",
      field("index", $.expression),
      "]",
    )),

    // Attribute splat:  expr[*].attr?
    splat_expr: ($) => prec.left(8, seq(
      field("expr", $.postfix_expr),
      "[",
      "*",
      "]",
      optional(seq(".", field("each", $.identifier))),
    )),

    // -----------------------------------------------------------------------
    // Primary expressions
    // -----------------------------------------------------------------------

    primary_expr: ($) => choice(
      $.literal_value,
      $.template_expr,
      $.heredoc,
      $.tuple_expr,
      $.object_expr,
      $.for_tuple_expr,
      $.for_object_expr,
      $.function_call,
      $.variable_expr,
      $.paren_expr,
    ),

    // Parenthesized expression
    paren_expr: ($) => seq("(", $.expression, ")"),

    // Variable (bare identifier — not a keyword)
    variable_expr: ($) => $.identifier,

    // Function call:  name(arg, arg, ...args?)
    function_call: ($) => seq(
      field("name", $.identifier),
      "(",
      optional($.argument_list),
      ")",
    ),

    argument_list: ($) => choice(
      // Normal arg list, optional trailing expand-final (`...`)
      seq(
        commaSep1($.expression),
        optional(seq(",", "...")),
      ),
      // Expand-only (single arg with ...)
      seq($.expression, "..."),
    ),

    // -----------------------------------------------------------------------
    // Collections
    // -----------------------------------------------------------------------

    // Tuple:  [ expr, expr, ... ]
    tuple_expr: ($) => seq(
      "[",
      optional(commaSep1($.expression)),
      optional(","),  // trailing comma
      "]",
    ),

    // Object:  { key = value, key = value, ... }
    // Keys can be identifiers or strings (HCL2 allows both)
    object_expr: ($) => seq(
      "{",
      optional(repeat($.object_elem)),
      "}",
    ),

    object_elem: ($) => seq(
      field("key",   choice($.identifier, $.string_lit)),
      "=",
      field("value", $.expression),
      optional(","),  // trailing comma
    ),

    // -----------------------------------------------------------------------
    // For expressions
    // -----------------------------------------------------------------------

    // [for val_var in collection : value_expr (if condition)?]
    // [for key_var, val_var in collection : value_expr (if condition)?]
    for_tuple_expr: ($) => seq(
      "[",
      "for",
      field("vars", $.for_vars),
      "in",
      field("collection", $.expression),
      ":",
      field("value_expr", $.expression),
      optional(seq("if", field("condition", $.expression))),
      "]",
    ),

    // {for val_var in collection : key_expr => value_expr (if condition)?}
    // {for key_var, val_var in collection : key_expr => value_expr (if condition)?}
    for_object_expr: ($) => seq(
      "{",
      "for",
      field("vars", $.for_vars),
      "in",
      field("collection", $.expression),
      ":",
      field("key_expr",   $.expression),
      "=>",
      field("value_expr", $.expression),
      optional(seq("if", field("condition", $.expression))),
      "}",
    ),

    // One or two loop variable identifiers
    for_vars: ($) => choice(
      // Single variable: for v in ...
      field("val_var", $.identifier),
      // Two variables: for k, v in ...
      seq(
        field("key_var", $.identifier),
        ",",
        field("val_var", $.identifier),
      ),
    ),

    // -----------------------------------------------------------------------
    // Template string interpolation:  "text ${expr} text"
    // -----------------------------------------------------------------------

    // The full string is a sequence of literal chars and interpolations.
    // Tree-sitter handles this via the quoted_string + template_interpolation
    // rules below.

    template_expr: ($) => seq(
      '"',
      repeat(choice(
        $.template_literal_chunk,
        $.template_interpolation,
      )),
      '"',
    ),

    template_literal_chunk: (_$) =>
      // Any chars that are not `"`, `\`, or `${`
      token(prec(-1, /([^"\\$]|\$(?!\{))+/)),

    template_interpolation: ($) => seq(
      "${",
      $.expression,
      "}",
    ),

    // -----------------------------------------------------------------------
    // Literals
    // -----------------------------------------------------------------------

    literal_value: ($) => choice(
      $.numeric_lit,
      $.bool_lit,
      $.null_lit,
      $.string_lit,
    ),

    // Numeric: integer, float, scientific notation
    // Examples: 42  3.14  1.5e10  2.0E-3  0x1F
    numeric_lit: (_$) => token(choice(
      // Hex integer
      /0[xX][0-9a-fA-F]+/,
      // Float with optional exponent
      /[0-9]+\.[0-9]+([eE][+-]?[0-9]+)?/,
      // Integer with optional exponent
      /[0-9]+([eE][+-]?[0-9]+)?/,
    )),

    bool_lit: (_$) => token(choice("true", "false")),

    null_lit: (_$) => token("null"),

    // Plain string (no interpolation) — used for block labels and object keys
    // Escape sequences: \n \r \t \\ \" \uXXXX \UXXXXXXXX
    string_lit: (_$) => token(seq(
      '"',
      repeat(choice(
        /[^"\\$\n]/,        // ordinary characters (no quote, backslash, $, newline)
        /\$(?!\{)/,         // literal $ that doesn't start interpolation
        seq("\\", choice(
          /[nrtf\\"]/,      // simple single-char escapes
          /u[0-9a-fA-F]{4}/, // unicode \uXXXX
          /U[0-9a-fA-F]{8}/, // unicode \UXXXXXXXX
        )),
      )),
      '"',
    )),

    // -----------------------------------------------------------------------
    // Heredoc  (standard and indented)
    //
    // Standard:   <<EOF\n  ...content...\nEOF
    // Indented:   <<-EOF\n  ...content...\nEOF  (strips leading whitespace)
    // -----------------------------------------------------------------------

    heredoc: ($) => choice(
      $.heredoc_standard,
      $.heredoc_indented,
    ),

    heredoc_standard: (_$) => token(seq(
      "<<",
      /[A-Z_][A-Z0-9_]*/,   // marker (conventionally uppercase)
      /\n/,
      /[^]*/,               // content (any chars including newlines)
      /[A-Z_][A-Z0-9_]*/,   // closing marker
    )),

    heredoc_indented: (_$) => token(seq(
      "<<-",
      /[A-Z_][A-Z0-9_]*/,
      /\n/,
      /[^]*/,
      /[A-Z_][A-Z0-9_]*/,
    )),

    // -----------------------------------------------------------------------
    // Identifiers
    //
    // HCL2 identifiers follow Unicode identifier rules; for simplicity here
    // we use the ASCII subset (letters, digits, underscores, hyphens).
    // The keywords `for`, `in`, `if`, `true`, `false`, `null` are not
    // reserved — they are context-sensitive.
    // -----------------------------------------------------------------------

    identifier: (_$) => /[a-zA-Z_][a-zA-Z0-9_\-]*/,

    // -----------------------------------------------------------------------
    // Comments
    // -----------------------------------------------------------------------

    comment_line: (_$) => token(choice(
      seq("#",  /.*/),
      seq("//", /.*/),
    )),

    comment_block: (_$) => token(seq(
      "/*",
      /[^]*?/,   // non-greedy any
      "*/",
    )),

  }, // end rules
}); // end grammar

// ---------------------------------------------------------------------------
// Helper — comma-separated list with at least one element
// ---------------------------------------------------------------------------

function commaSep1(rule) {
  return seq(rule, repeat(seq(",", rule)));
}

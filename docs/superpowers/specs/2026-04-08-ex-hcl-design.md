# ExHcl Design Spec

## Purpose

An Elixir library for parsing, decoding, manipulating, templating, and encoding HCL2 (HashiCorp Configuration Language). Designed for programmatic interaction with existing HCL files (Terraform, Vault, Consul, etc.) with full round-trip fidelity.

The library treats HCL as a peer to JSON: anything you can do to JSON, you can do to HCL. The data model is simple (Hickey) and the API makes HCL information visible and manipulable (Victor).

## Constraints

- Pure BEAM. No NIFs. Must work with `Mix.install` in Livebook.
- Single runtime dependency: NimbleParsec.
- AGPL-3.0 license.

## Architecture

```
                          HCL Text                    JSON Text
                            |                            |
                            v                            v
                   +------------------+          +--------------+
                   |  Parser.Lexer    |          |  ExHcl.Json  |
                   |  (NimbleParsec)  |          |   (Jason)    |
                   +--------+---------+          +------+-------+
                            | tokens                    |
                            v                           |
                   +------------------+                 |
                   | Parser.Grammar   |                 |
                   | (Pratt parser)   |                 |
                   +--------+---------+                 |
                            |                           |
                            v                           |
                   +------------------+                 |
                   | CommentAttacher  |                 |
                   +--------+---------+                 |
                            |                           |
                            v                           v
                    +------------------------------------------+
                    |           %Document{}                     |
                    |  +--------+ +-------+ +----------+       |
                    |  | Block  | | Attr  | | Comment  |       |
                    |  |        | |       | |          |       |
                    |  | labels | | expr -+-| Literal  |       |
                    |  | body[] | |       | | BinaryOp |       |
                    |  +--------+ +-------+ | FuncCall |       |
                    |                       | ForExpr  |       |
                    |                       | ...10    |       |
                    |                       +----------+       |
                    +----------+-------------------------------+
                               |
              +----------------+----------------+--------------+
              |                |                |              |
              v                v                v              v
     +--------------+ +--------------+ +-------------+ +------------+
     |   Decoder    | |   Encoder    | |  Template   | |  Access /  |
     |              | |              | |             | | Enumerable |
     | doc -> maps  | | doc -> HCL   | | to_template | |            |
     | + eval exprs | | round-trip   | | fill_templ  | | get_in     |
     |              | | fidelity     | | type check  | | put_in     |
     +------+-------+ +------+-------+ +-------------+ | Enum.*    |
            |                |                          +------------+
            v                v
      Plain Elixir       HCL Text
        Maps               (identical
                            comments,
                            whitespace)

    +---------------------------------------------+
    |            ExHcl (facade)                    |
    |  parse/2  decode/2  encode/1  walk/2         |
    |  to_template/1  fill_template/2              |
    +---------------------------------------------+

    +---------------------------------------------+
    |         tree-sitter-hcl/                     |
    |    grammar.js (spec artifact only)           |
    |    not a runtime dependency                  |
    +---------------------------------------------+

    Runtime deps: NimbleParsec, Jason
    Install:      Mix.install([{:ex_hcl, path: "."}])
```

Two inputs (HCL native, HCL JSON) converge on one document tree. Four outputs (decoded maps, encoded HCL text, templates, path-based access) diverge from it. The document tree is the center of gravity.

### Tree-Sitter Grammar (Specification Artifact)

A tree-sitter grammar for HCL2, maintained as part of this project. This is the canonical, testable definition of HCL2 syntax. It is not a runtime dependency. It serves as:

- The authoritative spec for what HCL2 looks like.
- A test oracle: the NimbleParsec parser is validated against it to ensure completeness.
- A reference for contributors to understand the language structure.

The grammar lives in `tree-sitter-hcl/` at the project root.

### Parser (NimbleParsec)

Parses HCL text into a document tree. NimbleParsec handles both lexing and parsing. The parser is validated against the tree-sitter grammar to ensure no spec gaps.

### Two-Layer Data Model

#### Document Tree (Literal Integrity)

Full-fidelity representation. Preserves block structure, attributes, expressions, comments, whitespace, and source positions. Nothing is discarded.

```elixir
%ExHcl.Document{
  body: [
    %ExHcl.Block{
      type: "resource",
      labels: ["aws_instance", "web"],
      body: [
        %ExHcl.Attr{
          name: "ami",
          expr: %ExHcl.Literal{value: "ami-abc123", raw: "\"ami-abc123\""},
          meta: %{line: 2, col: 3}
        }
      ],
      comments: [
        %ExHcl.Comment{text: "# managed by terraform", position: :leading}
      ],
      meta: %{line: 1, col: 1}
    }
  ]
}
```

Struct types in the document tree:

- `ExHcl.Document` — root container
- `ExHcl.Block` — type, labels, body, comments, meta
- `ExHcl.Attr` — name, expr, comments, meta
- `ExHcl.Comment` — text, position (:leading, :trailing, :inline, :floating)
- `ExHcl.Literal` — value (Elixir native), raw (original text)
- `ExHcl.Expr.*` — expression nodes (VarAccess, FuncCall, BinaryOp, UnaryOp, ForExpr, Conditional, TemplateExpr, Index, GetAttr, Splat)

#### Decoded Map (Conceptual Integrity)

Plain Elixir maps and lists. Expressions evaluated where possible.

```elixir
%{
  "resource" => %{
    "aws_instance" => %{
      "web" => %{
        "ami" => "ami-abc123",
        "instance_type" => "t2.micro"
      }
    }
  }
}
```

Block nesting follows Terraform conventions: each label level becomes a map key. Duplicate type+label combinations are not expected in well-formed HCL; the decoded map uses last-wins semantics matching Terraform's behavior. The document tree always preserves all blocks in source order.

Unevaluated expressions (when vars/functions are not provided) appear as:

```elixir
%ExHcl.Unevaluated{source: "var.size", node: %ExHcl.Expr.VarAccess{...}}
```

A single sentinel type. Callers check for `%ExHcl.Unevaluated{}` to detect unresolved values. The node field carries the full AST for later evaluation.

## API Surface

### Parsing

```elixir
ExHcl.parse(hcl_string)
#=> {:ok, %ExHcl.Document{...}}

ExHcl.parse(hcl_string, format: :json)
#=> {:ok, %ExHcl.Document{...}}  # HCL JSON syntax
```

Format is auto-detected by default. The `:format` option overrides detection.

### Decoding

```elixir
ExHcl.decode(hcl_string)
#=> {:ok, %{"resource" => %{...}}}

ExHcl.decode(hcl_string, vars: %{"region" => "us-east-1"}, functions: %{"upper" => &String.upcase/1})
#=> {:ok, %{...}}  # expressions evaluated with provided context
```

### Access and Traversal

Both document tree and decoded maps implement the `Access` behaviour. Standard `get_in/put_in/update_in` work on both.

```elixir
get_in(doc, ["resource", "aws_instance", "web", "ami"])
put_in(doc, ["resource", "aws_instance", "web", "instance_type"], "t3.micro")
```

Document tree implements `Enumerable` for traversal.

```elixir
ExHcl.walk(doc, fn
  %ExHcl.Attr{name: "ami"} = attr -> %{attr | expr: new_expr}
  node -> node
end)
```

### Encoding

```elixir
ExHcl.encode(doc)
#=> {:ok, "resource \"aws_instance\" \"web\" {\n  ..."}

ExHcl.encode_to_iodata(doc)
#=> {:ok, [...]}  # for performance
```

Round-trip guarantee: nodes that were not modified produce byte-identical output. Modified nodes get clean, canonical formatting.

### Templating

```elixir
{template_doc, variables} = ExHcl.to_template(doc)
```

`to_template/1` takes a document tree and returns:

- `template_doc` — the document tree with all literal values replaced by template variables (`${var.name}`)
- `variables` — a map of paths to type/example metadata

```elixir
%{
  ["resource", "aws_instance", "web", "ami"] => %{type: :string, example: "ami-abc123"},
  ["resource", "aws_instance", "web", "cidr_block"] => %{type: :cidr, example: "10.0.0.0/16"}
}
```

Filling a template:

```elixir
ExHcl.fill_template(template_doc, %{
  "ami" => "ami-xyz789",
  "cidr_block" => "10.1.0.0/16"
})
#=> {:ok, %ExHcl.Document{...}}
```

Type enforcement happens at fill time. Values are checked against the expected type for that slot (string, number, bool, CIDR, etc.). Invalid inputs produce clear error tuples.

### Type Enforcement

Types are enforced at the point of mutation, not as a separate validation pass. When modifying a document tree node via `put_in` or `fill_template`, the library checks that the new value is compatible with what HCL expects in that position.

HCL native types: string, number, bool, list, map.
Domain types (CIDR, ARN, etc.) are registered by the application via `ExHcl.Types.register/2`, which associates a type name with a validation function. The library ships with no domain types by default — only HCL native types are built in.

### JSON Syntax

HCL's JSON representation is supported transparently. `parse/1` and `decode/1` accept either native HCL or HCL JSON syntax. JSON strings are evaluated as HCL template expressions (with `${}` interpolation). The same document tree and API surface applies regardless of input format.

## Comment Attachment Rules

- A line comment (`#` or `//`) attaches as `:leading` to the next node below it.
- An inline comment (same line as code) attaches as `:trailing` or `:inline` to the node on that line.
- A blank line between a comment and the next node breaks attachment; the comment becomes `:floating` on the parent body.

This matches how humans read HCL and how `terraform fmt` treats comments.

## Expression Evaluation

Evaluation is optional. `decode/1` without vars/functions resolves all literals and leaves expressions as `%ExHcl.Unevaluated{}`. With context provided:

- `vars:` — a map of variable names to values, resolved during evaluation
- `functions:` — a map of function names to callables

The evaluator handles: arithmetic, comparison, logical operators, conditionals, `for` expressions, template interpolation, index/getattr access, splat expressions, and function calls.

## Module Structure

```
lib/
  ex_hcl.ex                  # Public API (parse, decode, encode, to_template, fill_template, walk)
  ex_hcl/
    parser.ex                # NimbleParsec parser
    document.ex              # Document struct + Access impl
    block.ex                 # Block struct
    attr.ex                  # Attr struct
    comment.ex               # Comment struct
    literal.ex               # Literal struct
    expr/                    # Expression node structs
      var_access.ex
      func_call.ex
      binary_op.ex
      unary_op.ex
      for_expr.ex
      conditional.ex
      template_expr.ex
      index.ex
      get_attr.ex
      splat.ex
    unevaluated.ex           # Unevaluated sentinel
    evaluator.ex             # Expression evaluation
    encoder.ex               # Document tree -> HCL text
    template.ex              # to_template / fill_template
    json.ex                  # HCL JSON syntax support
    types.ex                 # Type checking and domain type registry

tree-sitter-hcl/            # Tree-sitter grammar (spec artifact, not runtime)
  grammar.js
  test/
```

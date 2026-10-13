# ExHcl

Pure Elixir library for parsing, manipulating, and encoding [HCL2](https://github.com/hashicorp/hcl)
(HashiCorp Configuration Language). Treats HCL the way Jason treats JSON.

```elixir
{:ok, doc} = ExHcl.parse("""
resource "aws_instance" "web" {
  ami           = "ami-0c55b159cbfafe1f0"
  instance_type = "t3.micro"
  count         = 3
}
""")

# Query with get_in — blocks are navigable by type and labels
get_in(doc, ["resource", "aws_instance", "web", "ami"]).value
#=> "ami-0c55b159cbfafe1f0"

# Decode to plain maps
{:ok, map} = ExHcl.decode(hcl)
map["resource"]["aws_instance"]["web"]["count"]
#=> 3

# Modify and write back — comments and formatting preserved
updated = put_in(doc, ["resource", "aws_instance", "web", "instance_type"],
  %ExHcl.Literal{value: "t3a.micro", raw: ~s("t3a.micro")})
{:ok, text} = ExHcl.encode(updated)
```

## Install

```elixir
# In mix.exs
{:ex_hcl, "~> 0.1.0"}

# In Livebook
Mix.install([{:ex_hcl, "~> 0.1.0"}])
```

No NIFs. No C compiler. Works in Livebook with `Mix.install`.

Requires Elixir 1.20 or later.

## Type system

ExHcl builds under Elixir 1.20's set-theoretic type checker with
`warnings_as_errors` on, so an inferred type violation anywhere in `lib/`
fails `mix compile`. The checker works from patterns, guards, and cross-module
calls; it does not consult `@spec`. Every public function still has one, the
tree node types are shared through `t:ExHcl.body_node/0` and `t:ExHcl.expr/0`,
and `test/ex_hcl/typespec_test.exs` fails if a public function ships without
a spec.

```bash
mix compile --force   # type checker runs here; warnings are errors
mix test              # doctests + spec-coverage test
```

## What it does

```
    HCL Text ──> Parser ──> Document Tree ──> Decoded Maps
    JSON Text ──> Json   ─┘       │               │
                                  │               └─ plain %{} via decode/1
                                  │
                    ┌─────────────┼──────────────┐
                    │             │              │
                Encoder      Access/Enum    Template
                    │             │              │
                HCL Text    get_in/put_in   to_template
                             Enum.filter    fill_template
```

Two inputs (native HCL, HCL JSON) converge on one document tree.
Four outputs (maps, HCL text, path queries, templates) diverge from it.

## API

### Parse

```elixir
# Native HCL
{:ok, doc} = ExHcl.parse(hcl_string)

# HCL JSON syntax (auto-detected or explicit)
{:ok, doc} = ExHcl.parse(json_string, format: :json)
```

### Decode to maps

```elixir
{:ok, map} = ExHcl.decode(hcl_string)
# Blocks nest by type and labels:
# %{"resource" => %{"aws_instance" => %{"web" => %{"ami" => "ami-abc"}}}}

# With variable bindings for expression evaluation
{:ok, map} = ExHcl.decode(hcl_string, vars: %{"var" => %{"region" => "us-east-1"}})
```

### Navigate

The document tree implements `Access` and `Enumerable`:

```elixir
# Path-based access through block types and labels
get_in(doc, ["resource", "aws_instance", "web", "ami"])

# Modify in place
put_in(doc, ["resource", "aws_instance", "web", "ami"],
  %ExHcl.Literal{value: "ami-new", raw: ~s("ami-new")})

# Filter and enumerate
Enum.filter(doc, &match?(%ExHcl.Block{type: "resource"}, &1))
```

### Transform

```elixir
# Walk every node, apply transformations
updated = ExHcl.walk(doc, fn
  %ExHcl.Attr{name: "instance_type", expr: %ExHcl.Literal{value: type} = lit} = attr ->
    %{attr | expr: %{lit | value: String.replace(type, "t3.", "t3a.")}}
  node -> node
end)
```

### Encode

```elixir
{:ok, text} = ExHcl.encode(doc)
# Round-trip: comments, whitespace, and block ordering preserved
```

### Template

```elixir
# Extract all literal values into a reusable template
{template, variables} = ExHcl.to_template(doc)
# variables: %{["resource", "aws_instance", "web", "ami"] => %{type: :string, example: "ami-abc"}}

# Fill with new values (type-checked)
{:ok, filled} = ExHcl.fill_template(template, %{"resource_aws_instance_web_ami" => "ami-xyz"})
```

## Data model

Two layers, one API:

**Document tree** (literal integrity) — every block, attribute, comment, expression,
and whitespace choice preserved as Elixir structs. What you get from `parse/1`.

**Decoded maps** (conceptual integrity) — plain `%{}` maps and lists. What you get
from `decode/1`. Unresolved expressions appear as `%ExHcl.Unevaluated{}`.

Both support `get_in`/`put_in`. The document tree additionally supports `Enum`.

## Expression evaluation

HCL has a full expression language — arithmetic, conditionals, `for` loops,
function calls, template interpolation. ExHcl handles all of it.

Functions are resolved through `ExHcl.Functions`, a curated registry of safe,
pure data transformations. Ships with the standard HCL built-ins (upper, lower,
length, keys, flatten, jsonencode, etc.). Register custom functions:

```elixir
ExHcl.Functions.start_link([])
ExHcl.Functions.register("my_func", {&MyModule.my_func/1, 1})
```

No arbitrary function execution. No `apply` on user-provided references.

## Security

ExHcl is designed to parse untrusted input safely:

- **No arbitrary code execution** — functions go through a curated registry
- **Resource limits** — configurable caps on input size, nesting depth,
  heredoc size, for-loop iterations, and template depth
- **No NIFs** — pure BEAM, no C attack surface

Configure limits via application config:

```elixir
config :ex_hcl,
  max_input_bytes: 10_485_760,    # 10 MB
  max_nesting_depth: 100,
  max_expr_depth: 100,
  max_heredoc_bytes: 10_485_760,  # 10 MB
  max_for_iterations: 100_000,
  max_template_depth: 100
```

## Livebook demo

Open `demo.livemd` for an interactive walkthrough that parses Terraform configs,
generates resource tables, runs bulk transformations, and renders C4 deployment
diagrams — all from the HCL you paste in.

## Dependencies

- [NimbleParsec](https://hex.pm/packages/nimble_parsec) — lexer
- [Jason](https://hex.pm/packages/jason) — HCL JSON syntax
- [ex_doc](https://hex.pm/packages/ex_doc) — docs (dev only)

## License

AGPL-3.0-only

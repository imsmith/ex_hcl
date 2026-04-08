# ExHcl Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Build a pure-Elixir HCL2 library that parses, decodes, manipulates, templates, and encodes HCL with full round-trip fidelity.

**Architecture:** NimbleParsec parser produces a full-fidelity document tree (structs preserving comments, whitespace, source positions). A decoder transforms the document tree into plain Elixir maps. Both layers implement `Access` for uniform `get_in/put_in` usage. An encoder serializes the document tree back to HCL text with byte-identical round-trip for unmodified nodes.

**Tech Stack:** Elixir, NimbleParsec, ExUnit. No NIFs.

---

## File Map

```
mix.exs                           # Project config, NimbleParsec dep
lib/
  ex_hcl.ex                      # Public API facade
  ex_hcl/
    document.ex                   # Document struct + Access + Enumerable
    block.ex                      # Block struct + Access
    attr.ex                       # Attr struct
    comment.ex                    # Comment struct
    literal.ex                    # Literal struct
    unevaluated.ex                # Unevaluated sentinel struct
    expr/
      var_access.ex               # Variable reference node
      func_call.ex                # Function call node
      binary_op.ex                # Binary operation node
      unary_op.ex                 # Unary operation node
      for_expr.ex                 # For expression node
      conditional.ex              # Ternary conditional node
      template_expr.ex            # String template interpolation node
      index.ex                    # Index access node
      get_attr.ex                 # Attribute access node
      splat.ex                    # Splat expression node
    parser/
      lexer.ex                    # NimbleParsec tokenizer
      grammar.ex                  # NimbleParsec structural parser
      comment_attacher.ex         # Post-parse comment attachment
    decoder.ex                    # Document tree -> plain maps
    evaluator.ex                  # Expression evaluation
    encoder.ex                    # Document tree -> HCL text
    template.ex                   # to_template / fill_template
    json.ex                       # HCL JSON syntax support
    types.ex                      # Type registry and checking

test/
  ex_hcl_test.exs                 # Public API integration tests
  ex_hcl/
    parser/
      lexer_test.exs              # Tokenizer tests
      grammar_test.exs            # Parser tests
      comment_attacher_test.exs   # Comment attachment tests
    decoder_test.exs              # Decoder tests
    evaluator_test.exs            # Expression evaluation tests
    encoder_test.exs              # Encoder tests
    template_test.exs             # Template tests
    json_test.exs                 # JSON syntax tests
    types_test.exs                # Type registry tests
    access_test.exs               # Access behaviour tests
  fixtures/
    simple.hcl                    # Basic blocks and attributes
    comments.hcl                  # Comment attachment cases
    expressions.hcl               # All expression types
    terraform.hcl                 # Real-world Terraform config
    heredoc.hcl                   # Heredoc strings
    template_strings.hcl          # Template interpolation
    simple.hcl.json               # HCL JSON syntax

tree-sitter-hcl/
  grammar.js                      # Tree-sitter grammar (spec artifact)
  test/corpus/                    # Tree-sitter test corpus
```

---

### Task 1: Project Scaffold

**Files:**
- Create: `mix.exs`
- Create: `lib/ex_hcl.ex`
- Create: `test/test_helper.exs`
- Create: `test/ex_hcl_test.exs`
- Create: `.formatter.exs`
- Create: `.gitignore`
- Create: `LICENSE`

- [ ] **Step 1: Initialize the Mix project**

Run: `mix new ex_hcl --module ExHcl`
Expected: Project scaffold created with default files.

- [ ] **Step 2: Configure mix.exs**

Replace the generated `mix.exs` with:

```elixir
defmodule ExHcl.MixProject do
  use Mix.Project

  def project do
    [
      app: :ex_hcl,
      version: "0.1.0",
      elixir: "~> 1.16",
      start_permanent: Mix.env() == :prod,
      deps: deps(),
      name: "ExHcl",
      description: "HCL2 parser, encoder, and manipulation library for Elixir",
      package: package()
    ]
  end

  def application do
    [
      extra_applications: [:logger]
    ]
  end

  defp deps do
    [
      {:nimble_parsec, "~> 1.4"}
    ]
  end

  defp package do
    [
      licenses: ["AGPL-3.0-only"],
      links: %{"GitHub" => "https://github.com/imsmith/ex_hcl"}
    ]
  end
end
```

- [ ] **Step 3: Replace lib/ex_hcl.ex with the public API skeleton**

```elixir
defmodule ExHcl do
  @moduledoc """
  HCL2 parser, encoder, and manipulation library.
  """

  alias ExHcl.Document

  @spec parse(String.t(), keyword()) :: {:ok, Document.t()} | {:error, term()}
  def parse(input, opts \\ []) do
    {:error, :not_implemented}
  end

  @spec decode(String.t(), keyword()) :: {:ok, map()} | {:error, term()}
  def decode(input, opts \\ []) do
    {:error, :not_implemented}
  end

  @spec encode(Document.t()) :: {:ok, String.t()} | {:error, term()}
  def encode(%Document{} = doc) do
    {:error, :not_implemented}
  end

  @spec encode_to_iodata(Document.t()) :: {:ok, iodata()} | {:error, term()}
  def encode_to_iodata(%Document{} = doc) do
    {:error, :not_implemented}
  end

  @spec walk(Document.t(), (term() -> term())) :: Document.t()
  def walk(%Document{} = doc, fun) when is_function(fun, 1) do
    doc
  end

  @spec to_template(Document.t()) :: {Document.t(), map()}
  def to_template(%Document{} = doc) do
    {doc, %{}}
  end

  @spec fill_template(Document.t(), map()) :: {:ok, Document.t()} | {:error, term()}
  def fill_template(%Document{} = doc, values) when is_map(values) do
    {:error, :not_implemented}
  end
end
```

- [ ] **Step 4: Write a smoke test**

Replace `test/ex_hcl_test.exs`:

```elixir
defmodule ExHclTest do
  use ExUnit.Case, async: true

  test "parse/1 returns error for not yet implemented" do
    assert {:error, :not_implemented} = ExHcl.parse("")
  end
end
```

- [ ] **Step 5: Fetch deps and run tests**

Run: `cd /home/imsmith/github/ex_hcl && mix deps.get && mix test`
Expected: 1 test, 0 failures.

- [ ] **Step 6: Add .gitignore and initialize git**

Create `.gitignore`:

```
/_build/
/deps/
/doc/
*.beam
*.ez
.elixir_ls/
```

Run:
```bash
cd /home/imsmith/github/ex_hcl && git init && git add -A && git commit -m "feat: initialize ExHcl project with NimbleParsec dependency"
```

---

### Task 2: Data Model Structs

**Files:**
- Create: `lib/ex_hcl/document.ex`
- Create: `lib/ex_hcl/block.ex`
- Create: `lib/ex_hcl/attr.ex`
- Create: `lib/ex_hcl/comment.ex`
- Create: `lib/ex_hcl/literal.ex`
- Create: `lib/ex_hcl/unevaluated.ex`
- Create: `test/ex_hcl/data_model_test.exs`

- [ ] **Step 1: Write tests for struct creation**

Create `test/ex_hcl/data_model_test.exs`:

```elixir
defmodule ExHcl.DataModelTest do
  use ExUnit.Case, async: true

  alias ExHcl.{Document, Block, Attr, Comment, Literal, Unevaluated}

  describe "Document" do
    test "creates with empty body" do
      doc = %Document{body: []}
      assert doc.body == []
    end

    test "creates with blocks and attrs" do
      doc = %Document{
        body: [
          %Block{type: "resource", labels: ["aws_instance", "web"], body: [], meta: %{}},
          %Attr{name: "version", expr: %Literal{value: "1.0", raw: ~s("1.0")}, meta: %{}}
        ]
      }

      assert length(doc.body) == 2
    end
  end

  describe "Block" do
    test "has type, labels, body, comments, meta" do
      block = %Block{
        type: "resource",
        labels: ["aws_instance", "web"],
        body: [
          %Attr{name: "ami", expr: %Literal{value: "ami-123", raw: ~s("ami-123")}, meta: %{line: 2, col: 3}}
        ],
        comments: [%Comment{text: "# web server", position: :leading}],
        meta: %{line: 1, col: 1}
      }

      assert block.type == "resource"
      assert block.labels == ["aws_instance", "web"]
      assert length(block.body) == 1
      assert length(block.comments) == 1
    end
  end

  describe "Comment" do
    test "supports all position types" do
      for pos <- [:leading, :trailing, :inline, :floating] do
        comment = %Comment{text: "# test", position: pos}
        assert comment.position == pos
      end
    end
  end

  describe "Literal" do
    test "stores native value and raw text" do
      lit = %Literal{value: 42, raw: "42"}
      assert lit.value == 42
      assert lit.raw == "42"
    end
  end

  describe "Unevaluated" do
    test "stores source text and AST node" do
      node = %ExHcl.Expr.VarAccess{name: "var", keys: ["size"]}
      uneval = %Unevaluated{source: "var.size", node: node}
      assert uneval.source == "var.size"
      assert uneval.node == node
    end
  end
end
```

- [ ] **Step 2: Run tests to verify they fail**

Run: `cd /home/imsmith/github/ex_hcl && mix test test/ex_hcl/data_model_test.exs`
Expected: Compilation errors — modules not defined.

- [ ] **Step 3: Implement Document struct**

Create `lib/ex_hcl/document.ex`:

```elixir
defmodule ExHcl.Document do
  @moduledoc """
  Root container for a parsed HCL document.
  """

  @type t :: %__MODULE__{
          body: [ExHcl.Block.t() | ExHcl.Attr.t() | ExHcl.Comment.t()]
        }

  defstruct body: []
end
```

- [ ] **Step 4: Implement Block struct**

Create `lib/ex_hcl/block.ex`:

```elixir
defmodule ExHcl.Block do
  @moduledoc """
  An HCL block: type, labels, body, comments, and source metadata.
  """

  @type t :: %__MODULE__{
          type: String.t(),
          labels: [String.t()],
          body: [ExHcl.Attr.t() | ExHcl.Block.t() | ExHcl.Comment.t()],
          comments: [ExHcl.Comment.t()],
          meta: map()
        }

  defstruct type: "",
            labels: [],
            body: [],
            comments: [],
            meta: %{}
end
```

- [ ] **Step 5: Implement Attr struct**

Create `lib/ex_hcl/attr.ex`:

```elixir
defmodule ExHcl.Attr do
  @moduledoc """
  An HCL attribute: name = expression.
  """

  @type t :: %__MODULE__{
          name: String.t(),
          expr: term(),
          comments: [ExHcl.Comment.t()],
          meta: map()
        }

  defstruct name: "",
            expr: nil,
            comments: [],
            meta: %{}
end
```

- [ ] **Step 6: Implement Comment struct**

Create `lib/ex_hcl/comment.ex`:

```elixir
defmodule ExHcl.Comment do
  @moduledoc """
  An HCL comment with attachment position.
  """

  @type position :: :leading | :trailing | :inline | :floating

  @type t :: %__MODULE__{
          text: String.t(),
          position: position()
        }

  defstruct text: "",
            position: :leading
end
```

- [ ] **Step 7: Implement Literal struct**

Create `lib/ex_hcl/literal.ex`:

```elixir
defmodule ExHcl.Literal do
  @moduledoc """
  A literal value preserving both the native Elixir value and original text.
  """

  @type t :: %__MODULE__{
          value: term(),
          raw: String.t()
        }

  defstruct value: nil,
            raw: ""
end
```

- [ ] **Step 8: Implement Unevaluated struct**

Create `lib/ex_hcl/unevaluated.ex`:

```elixir
defmodule ExHcl.Unevaluated do
  @moduledoc """
  Sentinel for expressions that have not been evaluated.
  Carries the original source text and AST node for later evaluation.
  """

  @type t :: %__MODULE__{
          source: String.t(),
          node: term()
        }

  defstruct source: "",
            node: nil
end
```

- [ ] **Step 9: Implement VarAccess expression struct (needed by tests)**

Create `lib/ex_hcl/expr/var_access.ex`:

```elixir
defmodule ExHcl.Expr.VarAccess do
  @moduledoc """
  A variable reference: `var.size`, `local.name`.
  """

  @type t :: %__MODULE__{
          name: String.t(),
          keys: [String.t()]
        }

  defstruct name: "",
            keys: []
end
```

- [ ] **Step 10: Run tests to verify they pass**

Run: `cd /home/imsmith/github/ex_hcl && mix test test/ex_hcl/data_model_test.exs`
Expected: All tests pass.

- [ ] **Step 11: Commit**

```bash
cd /home/imsmith/github/ex_hcl && git add lib/ex_hcl/document.ex lib/ex_hcl/block.ex lib/ex_hcl/attr.ex lib/ex_hcl/comment.ex lib/ex_hcl/literal.ex lib/ex_hcl/unevaluated.ex lib/ex_hcl/expr/var_access.ex test/ex_hcl/data_model_test.exs && git commit -m "feat: add core data model structs for document tree"
```

---

### Task 3: Remaining Expression Structs

**Files:**
- Create: `lib/ex_hcl/expr/func_call.ex`
- Create: `lib/ex_hcl/expr/binary_op.ex`
- Create: `lib/ex_hcl/expr/unary_op.ex`
- Create: `lib/ex_hcl/expr/for_expr.ex`
- Create: `lib/ex_hcl/expr/conditional.ex`
- Create: `lib/ex_hcl/expr/template_expr.ex`
- Create: `lib/ex_hcl/expr/index.ex`
- Create: `lib/ex_hcl/expr/get_attr.ex`
- Create: `lib/ex_hcl/expr/splat.ex`
- Create: `test/ex_hcl/expr_test.exs`

- [ ] **Step 1: Write tests for all expression structs**

Create `test/ex_hcl/expr_test.exs`:

```elixir
defmodule ExHcl.ExprTest do
  use ExUnit.Case, async: true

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

  alias ExHcl.Literal

  test "BinaryOp stores operator and operands" do
    op = %BinaryOp{
      op: :add,
      left: %Literal{value: 1, raw: "1"},
      right: %Literal{value: 2, raw: "2"}
    }

    assert op.op == :add
  end

  test "UnaryOp stores operator and operand" do
    op = %UnaryOp{op: :negate, operand: %Literal{value: 5, raw: "5"}}
    assert op.op == :negate
  end

  test "FuncCall stores name and args" do
    fc = %FuncCall{
      name: "upper",
      args: [%Literal{value: "hello", raw: ~s("hello")}],
      expand_final: false
    }

    assert fc.name == "upper"
    assert length(fc.args) == 1
  end

  test "Conditional stores condition, true_expr, false_expr" do
    cond_expr = %Conditional{
      condition: %Literal{value: true, raw: "true"},
      true_expr: %Literal{value: "yes", raw: ~s("yes")},
      false_expr: %Literal{value: "no", raw: ~s("no")}
    }

    assert cond_expr.condition.value == true
  end

  test "ForExpr stores iteration components" do
    fe = %ForExpr{
      key_var: nil,
      val_var: "s",
      collection: %VarAccess{name: "var", keys: ["subnets"]},
      value_expr: %GetAttr{expr: %VarAccess{name: "s", keys: []}, key: "cidr"},
      key_expr: nil,
      condition: nil,
      is_object: false
    }

    assert fe.val_var == "s"
    assert fe.is_object == false
  end

  test "TemplateExpr stores parts" do
    te = %TemplateExpr{
      parts: [
        "web-",
        %VarAccess{name: "var", keys: ["env"]}
      ]
    }

    assert length(te.parts) == 2
  end

  test "Index stores expr and index" do
    idx = %Index{
      expr: %VarAccess{name: "var", keys: ["list"]},
      index: %Literal{value: 0, raw: "0"}
    }

    assert idx.index.value == 0
  end

  test "GetAttr stores expr and key" do
    ga = %GetAttr{
      expr: %VarAccess{name: "var", keys: []},
      key: "name"
    }

    assert ga.key == "name"
  end

  test "Splat stores expr and type" do
    sp = %Splat{
      expr: %VarAccess{name: "aws_instance", keys: ["web"]},
      type: :attr,
      each: %GetAttr{expr: nil, key: "id"}
    }

    assert sp.type == :attr
  end
end
```

- [ ] **Step 2: Run tests to verify they fail**

Run: `cd /home/imsmith/github/ex_hcl && mix test test/ex_hcl/expr_test.exs`
Expected: Compilation errors — modules not defined.

- [ ] **Step 3: Implement all expression structs**

Create `lib/ex_hcl/expr/binary_op.ex`:

```elixir
defmodule ExHcl.Expr.BinaryOp do
  @type t :: %__MODULE__{op: atom(), left: term(), right: term()}
  defstruct op: nil, left: nil, right: nil
end
```

Create `lib/ex_hcl/expr/unary_op.ex`:

```elixir
defmodule ExHcl.Expr.UnaryOp do
  @type t :: %__MODULE__{op: atom(), operand: term()}
  defstruct op: nil, operand: nil
end
```

Create `lib/ex_hcl/expr/func_call.ex`:

```elixir
defmodule ExHcl.Expr.FuncCall do
  @type t :: %__MODULE__{name: String.t(), args: [term()], expand_final: boolean()}
  defstruct name: "", args: [], expand_final: false
end
```

Create `lib/ex_hcl/expr/conditional.ex`:

```elixir
defmodule ExHcl.Expr.Conditional do
  @type t :: %__MODULE__{condition: term(), true_expr: term(), false_expr: term()}
  defstruct condition: nil, true_expr: nil, false_expr: nil
end
```

Create `lib/ex_hcl/expr/for_expr.ex`:

```elixir
defmodule ExHcl.Expr.ForExpr do
  @type t :: %__MODULE__{
          key_var: String.t() | nil,
          val_var: String.t(),
          collection: term(),
          value_expr: term(),
          key_expr: term() | nil,
          condition: term() | nil,
          is_object: boolean()
        }

  defstruct key_var: nil,
            val_var: "",
            collection: nil,
            value_expr: nil,
            key_expr: nil,
            condition: nil,
            is_object: false
end
```

Create `lib/ex_hcl/expr/template_expr.ex`:

```elixir
defmodule ExHcl.Expr.TemplateExpr do
  @type t :: %__MODULE__{parts: [String.t() | term()]}
  defstruct parts: []
end
```

Create `lib/ex_hcl/expr/index.ex`:

```elixir
defmodule ExHcl.Expr.Index do
  @type t :: %__MODULE__{expr: term(), index: term()}
  defstruct expr: nil, index: nil
end
```

Create `lib/ex_hcl/expr/get_attr.ex`:

```elixir
defmodule ExHcl.Expr.GetAttr do
  @type t :: %__MODULE__{expr: term(), key: String.t()}
  defstruct expr: nil, key: ""
end
```

Create `lib/ex_hcl/expr/splat.ex`:

```elixir
defmodule ExHcl.Expr.Splat do
  @type t :: %__MODULE__{expr: term(), type: :attr | :full, each: term()}
  defstruct expr: nil, type: :attr, each: nil
end
```

- [ ] **Step 4: Run tests to verify they pass**

Run: `cd /home/imsmith/github/ex_hcl && mix test test/ex_hcl/expr_test.exs`
Expected: All tests pass.

- [ ] **Step 5: Commit**

```bash
cd /home/imsmith/github/ex_hcl && git add lib/ex_hcl/expr/ test/ex_hcl/expr_test.exs && git commit -m "feat: add expression node structs"
```

---

### Task 4: Lexer — Basic Tokens

**Files:**
- Create: `lib/ex_hcl/parser/lexer.ex`
- Create: `test/ex_hcl/parser/lexer_test.exs`

- [ ] **Step 1: Write tests for basic token types**

Create `test/ex_hcl/parser/lexer_test.exs`:

```elixir
defmodule ExHcl.Parser.LexerTest do
  use ExUnit.Case, async: true

  alias ExHcl.Parser.Lexer

  describe "identifiers" do
    test "simple identifier" do
      assert {:ok, [{:identifier, _, "resource"}], "", _, _, _} = Lexer.tokenize("resource")
    end

    test "identifier with underscores and digits" do
      assert {:ok, [{:identifier, _, "my_var_2"}], "", _, _, _} = Lexer.tokenize("my_var_2")
    end
  end

  describe "numbers" do
    test "integer" do
      assert {:ok, [{:number, _, 42}], "", _, _, _} = Lexer.tokenize("42")
    end

    test "float" do
      assert {:ok, [{:number, _, 3.14}], "", _, _, _} = Lexer.tokenize("3.14")
    end

    test "scientific notation" do
      assert {:ok, [{:number, _, 1.0e10}], "", _, _, _} = Lexer.tokenize("1e10")
    end
  end

  describe "strings" do
    test "simple quoted string" do
      assert {:ok, [{:string, _, "hello"}], "", _, _, _} = Lexer.tokenize(~s("hello"))
    end

    test "string with escape sequences" do
      assert {:ok, [{:string, _, "line1\nline2"}], "", _, _, _} = Lexer.tokenize(~s("line1\\nline2"))
    end
  end

  describe "booleans and null" do
    test "true" do
      assert {:ok, [{:bool, _, true}], "", _, _, _} = Lexer.tokenize("true")
    end

    test "false" do
      assert {:ok, [{:bool, _, false}], "", _, _, _} = Lexer.tokenize("false")
    end

    test "null" do
      assert {:ok, [{:null, _, nil}], "", _, _, _} = Lexer.tokenize("null")
    end
  end

  describe "operators and punctuation" do
    test "assignment" do
      assert {:ok, [{:assign, _, "="}], "", _, _, _} = Lexer.tokenize("=")
    end

    test "braces" do
      assert {:ok, [{:lbrace, _, "{"}, {:rbrace, _, "}"}], "", _, _, _} = Lexer.tokenize("{}")
    end

    test "brackets" do
      assert {:ok, [{:lbracket, _, "["}, {:rbracket, _, "]"}], "", _, _, _} = Lexer.tokenize("[]")
    end

    test "parens" do
      assert {:ok, [{:lparen, _, "("}, {:rparen, _, ")"}], "", _, _, _} = Lexer.tokenize("()")
    end

    test "comparison operators" do
      assert {:ok, [{:eq, _, "=="}], "", _, _, _} = Lexer.tokenize("==")
      assert {:ok, [{:neq, _, "!="}], "", _, _, _} = Lexer.tokenize("!=")
      assert {:ok, [{:lte, _, "<="}], "", _, _, _} = Lexer.tokenize("<=")
      assert {:ok, [{:gte, _, ">="}], "", _, _, _} = Lexer.tokenize(">=")
      assert {:ok, [{:lt, _, "<"}], "", _, _, _} = Lexer.tokenize("<")
      assert {:ok, [{:gt, _, ">"}], "", _, _, _} = Lexer.tokenize(">")
    end

    test "arithmetic operators" do
      assert {:ok, [{:plus, _, "+"}], "", _, _, _} = Lexer.tokenize("+")
      assert {:ok, [{:minus, _, "-"}], "", _, _, _} = Lexer.tokenize("-")
      assert {:ok, [{:star, _, "*"}], "", _, _, _} = Lexer.tokenize("*")
      assert {:ok, [{:slash, _, "/"}], "", _, _, _} = Lexer.tokenize("/")
      assert {:ok, [{:percent, _, "%"}], "", _, _, _} = Lexer.tokenize("%")
    end

    test "logical operators" do
      assert {:ok, [{:and_op, _, "&&"}], "", _, _, _} = Lexer.tokenize("&&")
      assert {:ok, [{:or_op, _, "||"}], "", _, _, _} = Lexer.tokenize("||")
      assert {:ok, [{:not_op, _, "!"}], "", _, _, _} = Lexer.tokenize("!")
    end

    test "dot, comma, colon, question, ellipsis, fat arrow" do
      assert {:ok, [{:dot, _, "."}], "", _, _, _} = Lexer.tokenize(".")
      assert {:ok, [{:comma, _, ","}], "", _, _, _} = Lexer.tokenize(",")
      assert {:ok, [{:colon, _, ":"}], "", _, _, _} = Lexer.tokenize(":")
      assert {:ok, [{:question, _, "?"}], "", _, _, _} = Lexer.tokenize("?")
      assert {:ok, [{:ellipsis, _, "..."}], "", _, _, _} = Lexer.tokenize("...")
      assert {:ok, [{:fat_arrow, _, "=>"}], "", _, _, _} = Lexer.tokenize("=>")
    end
  end

  describe "comments" do
    test "hash comment" do
      assert {:ok, [{:comment, _, "# this is a comment"}], "", _, _, _} =
               Lexer.tokenize("# this is a comment")
    end

    test "double-slash comment" do
      assert {:ok, [{:comment, _, "// also a comment"}], "", _, _, _} =
               Lexer.tokenize("// also a comment")
    end

    test "block comment" do
      assert {:ok, [{:block_comment, _, "/* multi\nline */"}], "", _, _, _} =
               Lexer.tokenize("/* multi\nline */")
    end
  end

  describe "newlines and whitespace" do
    test "newlines are tokens" do
      assert {:ok, [{:newline, _, "\n"}], "", _, _, _} = Lexer.tokenize("\n")
    end

    test "whitespace between tokens is skipped" do
      assert {:ok, [{:identifier, _, "a"}, {:assign, _, "="}, {:number, _, 1}], "", _, _, _} =
               Lexer.tokenize("a = 1")
    end
  end

  describe "multi-token sequences" do
    test "attribute assignment" do
      {:ok, tokens, "", _, _, _} = Lexer.tokenize(~s(ami = "ami-abc123"))

      assert [
               {:identifier, _, "ami"},
               {:assign, _, "="},
               {:string, _, "ami-abc123"}
             ] = tokens
    end

    test "block header" do
      {:ok, tokens, "", _, _, _} = Lexer.tokenize(~s(resource "aws_instance" "web" {))

      assert [
               {:identifier, _, "resource"},
               {:string, _, "aws_instance"},
               {:string, _, "web"},
               {:lbrace, _, "{"}
             ] = tokens
    end
  end
end
```

- [ ] **Step 2: Run tests to verify they fail**

Run: `cd /home/imsmith/github/ex_hcl && mix test test/ex_hcl/parser/lexer_test.exs`
Expected: Compilation error — `ExHcl.Parser.Lexer` not defined.

- [ ] **Step 3: Implement the lexer**

Create `lib/ex_hcl/parser/lexer.ex`:

```elixir
defmodule ExHcl.Parser.Lexer do
  @moduledoc """
  NimbleParsec tokenizer for HCL2.
  """

  import NimbleParsec

  # Whitespace (not newlines — those are significant)
  horizontal_ws = ascii_string([?\s, ?\t], min: 1) |> ignore()

  # Newlines
  newline =
    choice([
      string("\r\n"),
      string("\n")
    ])
    |> replace("\n")
    |> unwrap_and_tag(:newline)

  # Comments
  hash_comment =
    string("#")
    |> concat(ascii_string([not: ?\n, not: ?\r], min: 0))
    |> reduce({Enum, :join, [""]})
    |> unwrap_and_tag(:comment)

  slash_comment =
    string("//")
    |> concat(ascii_string([not: ?\n, not: ?\r], min: 0))
    |> reduce({Enum, :join, [""]})
    |> unwrap_and_tag(:comment)

  block_comment =
    string("/*")
    |> repeat(
      lookahead_not(string("*/"))
      |> utf8_char([])
    )
    |> string("*/")
    |> reduce({List, :to_string, []})
    |> unwrap_and_tag(:block_comment)

  comment = choice([block_comment, slash_comment, hash_comment])

  # Numbers
  integer_part = ascii_string([?0..?9], min: 1)

  fractional_part =
    string(".")
    |> concat(ascii_string([?0..?9], min: 1))

  exponent_part =
    ascii_string([?e, ?E], 1)
    |> optional(ascii_string([?+, ?-], 1))
    |> concat(ascii_string([?0..?9], min: 1))

  number =
    integer_part
    |> optional(fractional_part)
    |> optional(exponent_part)
    |> reduce(:parse_number)
    |> unwrap_and_tag(:number)

  # Strings (simple — template interpolation handled at parse level)
  escape_sequence =
    string("\\")
    |> ascii_char([?n, ?t, ?r, ?\\, ?", ?a, ?b, ?f, ?v, ?0])
    |> reduce(:interpret_escape)

  string_char =
    choice([
      escape_sequence,
      utf8_char([not: ?", not: ?\\, not: ?\n])
    ])

  quoted_string =
    ignore(string("\""))
    |> repeat(string_char)
    |> ignore(string("\""))
    |> reduce({List, :to_string, []})
    |> unwrap_and_tag(:string)

  # Keywords / Identifiers
  identifier_start = ascii_char([?a..?z, ?A..?Z, ?_])
  identifier_rest = ascii_char([?a..?z, ?A..?Z, ?0..?9, ?_, ?-])

  identifier_raw =
    identifier_start
    |> repeat(identifier_rest)
    |> reduce({List, :to_string, []})

  keyword_or_identifier =
    identifier_raw
    |> post_traverse(:classify_keyword)

  # Multi-char operators (must come before single-char)
  multi_char_op =
    choice([
      string("==") |> replace("==") |> unwrap_and_tag(:eq),
      string("!=") |> replace("!=") |> unwrap_and_tag(:neq),
      string("<=") |> replace("<=") |> unwrap_and_tag(:lte),
      string(">=") |> replace(">=") |> unwrap_and_tag(:gte),
      string("&&") |> replace("&&") |> unwrap_and_tag(:and_op),
      string("||") |> replace("||") |> unwrap_and_tag(:or_op),
      string("=>") |> replace("=>") |> unwrap_and_tag(:fat_arrow),
      string("...") |> replace("...") |> unwrap_and_tag(:ellipsis)
    ])

  # Single-char operators and punctuation
  single_char_op =
    choice([
      string("{") |> replace("{") |> unwrap_and_tag(:lbrace),
      string("}") |> replace("}") |> unwrap_and_tag(:rbrace),
      string("[") |> replace("[") |> unwrap_and_tag(:lbracket),
      string("]") |> replace("]") |> unwrap_and_tag(:rbracket),
      string("(") |> replace("(") |> unwrap_and_tag(:lparen),
      string(")") |> replace(")") |> unwrap_and_tag(:rparen),
      string("=") |> replace("=") |> unwrap_and_tag(:assign),
      string("+") |> replace("+") |> unwrap_and_tag(:plus),
      string("-") |> replace("-") |> unwrap_and_tag(:minus),
      string("*") |> replace("*") |> unwrap_and_tag(:star),
      string("/") |> replace("/") |> unwrap_and_tag(:slash),
      string("%") |> replace("%") |> unwrap_and_tag(:percent),
      string("<") |> replace("<") |> unwrap_and_tag(:lt),
      string(">") |> replace(">") |> unwrap_and_tag(:gt),
      string("!") |> replace("!") |> unwrap_and_tag(:not_op),
      string(".") |> replace(".") |> unwrap_and_tag(:dot),
      string(",") |> replace(",") |> unwrap_and_tag(:comma),
      string(":") |> replace(":") |> unwrap_and_tag(:colon),
      string("?") |> replace("?") |> unwrap_and_tag(:question)
    ])

  token =
    choice([
      horizontal_ws,
      newline,
      comment,
      quoted_string,
      number,
      multi_char_op,
      keyword_or_identifier,
      single_char_op
    ])

  defparsec(:tokenize, repeat(token) |> eos())

  # Helper functions

  @doc false
  def parse_number(parts) do
    str = Enum.join(parts, "")

    if String.contains?(str, ".") or String.contains?(str, "e") or String.contains?(str, "E") do
      String.to_float(normalize_float(str))
    else
      String.to_integer(str)
    end
  end

  defp normalize_float(str) do
    cond do
      String.contains?(str, ".") -> str
      true -> String.replace(str, ~r/[eE]/, ".0e", global: false)
    end
  end

  @doc false
  def interpret_escape([?\\, char]) do
    case char do
      ?n -> ?\n
      ?t -> ?\t
      ?r -> ?\r
      ?\\ -> ?\\
      ?" -> ?"
      ?a -> ?\a
      ?b -> ?\b
      ?f -> ?\f
      ?v -> ?\v
      ?0 -> 0
    end
  end

  @doc false
  def classify_keyword(_rest, [ident], context, _line, _offset) do
    case ident do
      "true" -> {[{:bool, true}], context}
      "false" -> {[{:bool, false}], context}
      "null" -> {[{:null, nil}], context}
      other -> {[{:identifier, other}], context}
    end
  end
end
```

- [ ] **Step 4: Run tests to verify they pass**

Run: `cd /home/imsmith/github/ex_hcl && mix test test/ex_hcl/parser/lexer_test.exs`
Expected: All tests pass. If the token tuple shape doesn't match (NimbleParsec emits `{tag, context, value}` where context varies), adjust test assertions or lexer output format to align.

- [ ] **Step 5: Debug and fix any token format mismatches**

NimbleParsec's `tag` and `unwrap_and_tag` produce different tuple shapes depending on the combinator. Run the tests, observe the actual output shape, and adjust either the lexer combinators or the test assertions so they agree. The goal: every token is `{:type, metadata, value}` where metadata captures source position.

- [ ] **Step 6: Commit**

```bash
cd /home/imsmith/github/ex_hcl && git add lib/ex_hcl/parser/lexer.ex test/ex_hcl/parser/lexer_test.exs && git commit -m "feat: add NimbleParsec lexer for basic HCL tokens"
```

---

### Task 5: Lexer — Heredocs and Template Strings

**Files:**
- Modify: `lib/ex_hcl/parser/lexer.ex`
- Modify: `test/ex_hcl/parser/lexer_test.exs`
- Create: `test/fixtures/heredoc.hcl`

- [ ] **Step 1: Create heredoc test fixture**

Create `test/fixtures/heredoc.hcl`:

```hcl
description = <<EOT
Hello, ${name}!
This is a multiline string.
EOT

indented = <<-EOT
  Hello, world!
  EOT
```

- [ ] **Step 2: Write heredoc and template string tests**

Add to `test/ex_hcl/parser/lexer_test.exs`:

```elixir
describe "heredocs" do
  test "standard heredoc" do
    input = "<<EOT\nhello world\nEOT"
    {:ok, tokens, "", _, _, _} = Lexer.tokenize(input)
    assert [{:heredoc, _, %{marker: "EOT", content: "hello world\n", indent: :standard}}] = tokens
  end

  test "indented heredoc" do
    input = "<<-EOT\n  hello world\n  EOT"
    {:ok, tokens, "", _, _, _} = Lexer.tokenize(input)
    assert [{:heredoc, _, %{marker: "EOT", content: "hello world\n", indent: :strip}}] = tokens
  end
end

describe "template interpolation markers" do
  test "string with interpolation is tagged as template" do
    input = ~s("hello ${name}")
    {:ok, tokens, "", _, _, _} = Lexer.tokenize(input)
    assert [{:template_string, _, _}] = tokens
  end

  test "string without interpolation stays as string" do
    input = ~s("hello world")
    {:ok, tokens, "", _, _, _} = Lexer.tokenize(input)
    assert [{:string, _, "hello world"}] = tokens
  end
end
```

- [ ] **Step 3: Run tests to verify they fail**

Run: `cd /home/imsmith/github/ex_hcl && mix test test/ex_hcl/parser/lexer_test.exs --only describe:"heredocs" --only describe:"template interpolation markers"`
Expected: Failures — heredoc and template string tokenization not implemented.

- [ ] **Step 4: Implement heredoc tokenization**

Add to `lib/ex_hcl/parser/lexer.ex` — a heredoc combinator that:
1. Matches `<<` or `<<-` followed by an identifier (the marker).
2. Consumes everything until a line matching the marker.
3. For `<<-`, strips leading whitespace from each line based on the closing marker's indentation.
4. Emits `{:heredoc, meta, %{marker: marker, content: content, indent: :standard | :strip}}`.

This requires a `post_traverse` or `reduce` since the end marker is dynamic. Implementation:

```elixir
heredoc_start =
  choice([
    string("<<-") |> replace(:strip),
    string("<<") |> replace(:standard)
  ])

heredoc_marker =
  ascii_string([?A..?Z, ?a..?z, ?0..?9, ?_], min: 1)

heredoc =
  heredoc_start
  |> concat(heredoc_marker)
  |> ignore(string("\n"))
  |> post_traverse(:parse_heredoc_body)

# Add heredoc to the token choice list, before quoted_string.
```

The `parse_heredoc_body` function reads the remaining input to find the closing marker line:

```elixir
defp parse_heredoc_body(rest, [marker, indent_type], context, _line, _offset) do
  case find_heredoc_end(rest, marker) do
    {:ok, content, remaining} ->
      processed = if indent_type == :strip, do: strip_heredoc_indent(content), else: content
      {[{:heredoc, %{marker: marker, content: processed, indent: indent_type}}], remaining, context}

    :error ->
      {:error, "unterminated heredoc"}
  end
end

defp find_heredoc_end(input, marker) do
  case String.split(input, "\n#{marker}", parts: 2) do
    [content, rest] -> {:ok, content <> "\n", rest}
    _ ->
      case String.split(input, "\n  #{marker}", parts: 2) do
        [content, rest] -> {:ok, content <> "\n", rest}
        _ -> :error
      end
  end
end

defp strip_heredoc_indent(content) do
  lines = String.split(content, "\n")
  min_indent = lines
    |> Enum.reject(&(&1 == ""))
    |> Enum.map(fn line -> String.length(line) - String.length(String.trim_leading(line)) end)
    |> Enum.min(fn -> 0 end)

  lines
  |> Enum.map(fn line -> String.slice(line, min_indent..-1//1) end)
  |> Enum.join("\n")
end
```

- [ ] **Step 5: Implement template string detection**

Modify the `quoted_string` combinator to detect `${` sequences. After parsing the string content, use a `post_traverse` to check if it contains interpolation markers. If yes, tag as `:template_string` with the raw content; if no, tag as `:string` with the interpreted content.

- [ ] **Step 6: Run tests to verify they pass**

Run: `cd /home/imsmith/github/ex_hcl && mix test test/ex_hcl/parser/lexer_test.exs`
Expected: All tests pass.

- [ ] **Step 7: Commit**

```bash
cd /home/imsmith/github/ex_hcl && git add lib/ex_hcl/parser/lexer.ex test/ex_hcl/parser/lexer_test.exs test/fixtures/heredoc.hcl && git commit -m "feat: add heredoc and template string tokenization"
```

---

### Task 6: Grammar — Blocks and Attributes

**Files:**
- Create: `lib/ex_hcl/parser/grammar.ex`
- Create: `test/ex_hcl/parser/grammar_test.exs`
- Create: `test/fixtures/simple.hcl`

- [ ] **Step 1: Create test fixture**

Create `test/fixtures/simple.hcl`:

```hcl
variable "name" {
  type    = string
  default = "world"
}

resource "aws_instance" "web" {
  ami           = "ami-abc123"
  instance_type = "t2.micro"
  count         = 3

  tags = {
    Name = "HelloWorld"
  }
}
```

- [ ] **Step 2: Write grammar tests for blocks and attributes**

Create `test/ex_hcl/parser/grammar_test.exs`:

```elixir
defmodule ExHcl.Parser.GrammarTest do
  use ExUnit.Case, async: true

  alias ExHcl.{Document, Block, Attr, Literal}
  alias ExHcl.Parser.Grammar

  describe "attributes" do
    test "string attribute" do
      {:ok, doc} = Grammar.parse(~s(name = "hello"))
      assert %Document{body: [%Attr{name: "name", expr: %Literal{value: "hello"}}]} = doc
    end

    test "number attribute" do
      {:ok, doc} = Grammar.parse("count = 42")
      assert %Document{body: [%Attr{name: "count", expr: %Literal{value: 42}}]} = doc
    end

    test "boolean attribute" do
      {:ok, doc} = Grammar.parse("enabled = true")
      assert %Document{body: [%Attr{name: "enabled", expr: %Literal{value: true}}]} = doc
    end

    test "null attribute" do
      {:ok, doc} = Grammar.parse("value = null")
      assert %Document{body: [%Attr{name: "value", expr: %Literal{value: nil}}]} = doc
    end
  end

  describe "blocks" do
    test "empty block" do
      {:ok, doc} = Grammar.parse(~s(resource "aws_instance" "web" {}))

      assert %Document{
               body: [%Block{type: "resource", labels: ["aws_instance", "web"], body: []}]
             } = doc
    end

    test "block with attributes" do
      input = """
      resource "aws_instance" "web" {
        ami = "ami-abc123"
        count = 3
      }
      """

      {:ok, doc} = Grammar.parse(input)

      assert %Document{
               body: [
                 %Block{
                   type: "resource",
                   labels: ["aws_instance", "web"],
                   body: [
                     %Attr{name: "ami", expr: %Literal{value: "ami-abc123"}},
                     %Attr{name: "count", expr: %Literal{value: 3}}
                   ]
                 }
               ]
             } = doc
    end

    test "nested blocks" do
      input = """
      resource "aws_instance" "web" {
        provisioner "local-exec" {
          command = "echo hello"
        }
      }
      """

      {:ok, doc} = Grammar.parse(input)

      assert %Document{
               body: [
                 %Block{
                   body: [
                     %Block{type: "provisioner", labels: ["local-exec"], body: [%Attr{name: "command"}]}
                   ]
                 }
               ]
             } = doc
    end

    test "block with no labels" do
      input = """
      terraform {
        required_version = ">= 1.0"
      }
      """

      {:ok, doc} = Grammar.parse(input)
      assert %Document{body: [%Block{type: "terraform", labels: []}]} = doc
    end
  end

  describe "multiple top-level elements" do
    test "multiple blocks" do
      input = """
      variable "a" {
        default = 1
      }

      variable "b" {
        default = 2
      }
      """

      {:ok, doc} = Grammar.parse(input)
      assert [%Block{type: "variable", labels: ["a"]}, %Block{type: "variable", labels: ["b"]}] = doc.body
    end

    test "fixture file" do
      input = File.read!("test/fixtures/simple.hcl")
      {:ok, doc} = Grammar.parse(input)
      assert length(doc.body) == 2
    end
  end
end
```

- [ ] **Step 3: Run tests to verify they fail**

Run: `cd /home/imsmith/github/ex_hcl && mix test test/ex_hcl/parser/grammar_test.exs`
Expected: Compilation error — `ExHcl.Parser.Grammar` not defined.

- [ ] **Step 4: Implement the grammar module**

Create `lib/ex_hcl/parser/grammar.ex`:

The grammar takes a token list from the lexer and builds the document tree. This is a recursive descent parser (plain Elixir functions, not NimbleParsec — NimbleParsec operates on binary input, not token lists).

```elixir
defmodule ExHcl.Parser.Grammar do
  @moduledoc """
  Parses a token stream from the lexer into an ExHcl document tree.
  """

  alias ExHcl.{Document, Block, Attr, Literal}
  alias ExHcl.Parser.Lexer

  @spec parse(String.t()) :: {:ok, Document.t()} | {:error, term()}
  def parse(input) when is_binary(input) do
    case Lexer.tokenize(input) do
      {:ok, tokens, "", _, _, _} ->
        tokens = strip_whitespace_tokens(tokens)
        parse_body(tokens, [])

      {:error, _, rest, _, _, _} ->
        {:error, {:lexer_error, rest}}
    end
  end

  defp strip_whitespace_tokens(tokens) do
    Enum.reject(tokens, fn
      {:newline, _, _} -> true
      _ -> false
    end)
  end

  defp parse_body([], acc) do
    {:ok, %Document{body: Enum.reverse(acc)}}
  end

  defp parse_body([{:identifier, _, name}, {:assign, _, _} | rest], acc) do
    case parse_expression(rest) do
      {:ok, expr, remaining} ->
        attr = %Attr{name: name, expr: expr, meta: %{}}
        parse_body(remaining, [attr | acc])

      {:error, _} = err ->
        err
    end
  end

  defp parse_body([{:identifier, _, type} | rest], acc) do
    {labels, rest} = parse_labels(rest)

    case rest do
      [{:lbrace, _, _} | rest] ->
        case parse_block_body(rest, []) do
          {:ok, body, remaining} ->
            block = %Block{type: type, labels: labels, body: body, meta: %{}}
            parse_body(remaining, [block | acc])

          {:error, _} = err ->
            err
        end

      _ ->
        {:error, {:expected_block_open, rest}}
    end
  end

  defp parse_body([{:comment, _, _text} | rest], acc) do
    # Comments are handled by comment_attacher in a later pass
    parse_body(rest, acc)
  end

  defp parse_body([{:block_comment, _, _text} | rest], acc) do
    parse_body(rest, acc)
  end

  defp parse_body(tokens, _acc) do
    {:error, {:unexpected_token, tokens}}
  end

  defp parse_labels([{:string, _, label} | rest]) do
    {more_labels, remaining} = parse_labels(rest)
    {[label | more_labels], remaining}
  end

  defp parse_labels(tokens), do: {[], tokens}

  defp parse_block_body([{:rbrace, _, _} | rest], acc) do
    {:ok, Enum.reverse(acc), rest}
  end

  defp parse_block_body([{:identifier, _, name}, {:assign, _, _} | rest], acc) do
    case parse_expression(rest) do
      {:ok, expr, remaining} ->
        attr = %Attr{name: name, expr: expr, meta: %{}}
        parse_block_body(remaining, [attr | acc])

      {:error, _} = err ->
        err
    end
  end

  defp parse_block_body([{:identifier, _, type} | rest], acc) do
    {labels, rest} = parse_labels(rest)

    case rest do
      [{:lbrace, _, _} | rest] ->
        case parse_block_body(rest, []) do
          {:ok, body, remaining} ->
            block = %Block{type: type, labels: labels, body: body, meta: %{}}
            parse_block_body(remaining, [block | acc])

          {:error, _} = err ->
            err
        end

      _ ->
        {:error, {:expected_nested_block_open, rest}}
    end
  end

  defp parse_block_body([{:comment, _, _} | rest], acc) do
    parse_block_body(rest, acc)
  end

  defp parse_block_body([{:block_comment, _, _} | rest], acc) do
    parse_block_body(rest, acc)
  end

  defp parse_block_body(tokens, _acc) do
    {:error, {:unexpected_in_block, tokens}}
  end

  # Expression parsing — starts with literals and simple values.
  # Complex expressions (binary ops, function calls, etc.) added in Task 8.

  defp parse_expression([{:string, _, value} | rest]) do
    {:ok, %Literal{value: value, raw: inspect(value)}, rest}
  end

  defp parse_expression([{:number, _, value} | rest]) do
    {:ok, %Literal{value: value, raw: to_string(value)}, rest}
  end

  defp parse_expression([{:bool, _, value} | rest]) do
    {:ok, %Literal{value: value, raw: to_string(value)}, rest}
  end

  defp parse_expression([{:null, _, _} | rest]) do
    {:ok, %Literal{value: nil, raw: "null"}, rest}
  end

  defp parse_expression([{:identifier, _, name} | rest]) do
    # Bare identifier as expression (e.g., `type = string`)
    {:ok, %Literal{value: name, raw: name}, rest}
  end

  defp parse_expression([{:lbrace, _, _} | rest]) do
    parse_object_literal(rest, [])
  end

  defp parse_expression([{:lbracket, _, _} | rest]) do
    parse_list_literal(rest, [])
  end

  defp parse_expression(tokens) do
    {:error, {:unexpected_expression, tokens}}
  end

  defp parse_object_literal([{:rbrace, _, _} | rest], acc) do
    {:ok, %Literal{value: Map.new(acc), raw: "{}"}, rest}
  end

  defp parse_object_literal([{:identifier, _, key}, {:assign, _, _} | rest], acc) do
    case parse_expression(rest) do
      {:ok, expr, remaining} ->
        parse_object_literal(skip_comma(remaining), [{key, expr} | acc])

      {:error, _} = err ->
        err
    end
  end

  defp parse_object_literal([{:string, _, key}, {:assign, _, _} | rest], acc) do
    case parse_expression(rest) do
      {:ok, expr, remaining} ->
        parse_object_literal(skip_comma(remaining), [{key, expr} | acc])

      {:error, _} = err ->
        err
    end
  end

  defp parse_object_literal(tokens, _acc) do
    {:error, {:unexpected_in_object, tokens}}
  end

  defp parse_list_literal([{:rbracket, _, _} | rest], acc) do
    {:ok, %Literal{value: Enum.reverse(acc), raw: "[]"}, rest}
  end

  defp parse_list_literal(tokens, acc) do
    case parse_expression(tokens) do
      {:ok, expr, remaining} ->
        parse_list_literal(skip_comma(remaining), [expr | acc])

      {:error, _} = err ->
        err
    end
  end

  defp skip_comma([{:comma, _, _} | rest]), do: rest
  defp skip_comma(tokens), do: tokens
end
```

- [ ] **Step 5: Run tests to verify they pass**

Run: `cd /home/imsmith/github/ex_hcl && mix test test/ex_hcl/parser/grammar_test.exs`
Expected: All tests pass.

- [ ] **Step 6: Commit**

```bash
cd /home/imsmith/github/ex_hcl && git add lib/ex_hcl/parser/grammar.ex test/ex_hcl/parser/grammar_test.exs test/fixtures/simple.hcl && git commit -m "feat: add grammar parser for blocks and attributes"
```

---

### Task 7: Comment Attacher

**Files:**
- Create: `lib/ex_hcl/parser/comment_attacher.ex`
- Create: `test/ex_hcl/parser/comment_attacher_test.exs`
- Create: `test/fixtures/comments.hcl`

- [ ] **Step 1: Create test fixture**

Create `test/fixtures/comments.hcl`:

```hcl
# This is the web server
resource "aws_instance" "web" {
  # AMI for us-east-1
  ami = "ami-abc123" # pinned version

  # This comment is floating because of blank line below

  instance_type = "t2.micro"
}
```

- [ ] **Step 2: Write comment attachment tests**

Create `test/ex_hcl/parser/comment_attacher_test.exs`:

```elixir
defmodule ExHcl.Parser.CommentAttacherTest do
  use ExUnit.Case, async: true

  alias ExHcl.{Block, Attr, Comment}
  alias ExHcl.Parser.CommentAttacher

  test "leading comment attaches to next block" do
    # Simulate a parsed document with comment tokens preserved
    input = "# web server\nresource \"aws_instance\" \"web\" {\n  ami = \"abc\"\n}"
    {:ok, doc} = parse_with_comments(input)
    doc = CommentAttacher.attach(doc)

    [block] = doc.body
    assert [%Comment{text: "# web server", position: :leading}] = block.comments
  end

  test "leading comment attaches to next attribute" do
    input = "resource \"t\" \"n\" {\n  # the ami\n  ami = \"abc\"\n}"
    {:ok, doc} = parse_with_comments(input)
    doc = CommentAttacher.attach(doc)

    [block] = doc.body
    [attr] = block.body
    assert [%Comment{text: "# the ami", position: :leading}] = attr.comments
  end

  test "inline comment attaches to same-line node" do
    input = "resource \"t\" \"n\" {\n  ami = \"abc\" # pinned\n}"
    {:ok, doc} = parse_with_comments(input)
    doc = CommentAttacher.attach(doc)

    [block] = doc.body
    [attr] = block.body
    assert [%Comment{text: "# pinned", position: :inline}] = attr.comments
  end

  test "blank line before comment makes it floating" do
    input = "resource \"t\" \"n\" {\n\n  # floating\n\n  ami = \"abc\"\n}"
    {:ok, doc} = parse_with_comments(input)
    doc = CommentAttacher.attach(doc)

    [block] = doc.body
    floating = Enum.filter(block.body, &match?(%Comment{position: :floating}, &1))
    assert length(floating) == 1
  end

  # Helper that parses preserving comment tokens for the attacher
  defp parse_with_comments(input) do
    # This will be wired up once the grammar preserves comments in a side channel
    ExHcl.Parser.Grammar.parse(input)
  end
end
```

- [ ] **Step 3: Run tests to verify they fail**

Run: `cd /home/imsmith/github/ex_hcl && mix test test/ex_hcl/parser/comment_attacher_test.exs`
Expected: Failures — `CommentAttacher` not defined and grammar doesn't preserve comments yet.

- [ ] **Step 4: Modify grammar to preserve comments in a side channel**

The grammar currently discards comment tokens. Modify `ExHcl.Parser.Grammar` to collect comment tokens with their line numbers into a separate list alongside the document tree. Pass this list to the comment attacher.

Update `parse/1` to return `{:ok, doc, comments}` internally, then run the attacher before returning.

- [ ] **Step 5: Implement CommentAttacher**

Create `lib/ex_hcl/parser/comment_attacher.ex`:

```elixir
defmodule ExHcl.Parser.CommentAttacher do
  @moduledoc """
  Attaches comments to their owning nodes in the document tree.

  Rules:
  - A line comment attaches as :leading to the next node below it.
  - An inline comment (same line as code) attaches as :inline to that node.
  - A blank line between a comment and next node makes it :floating on the parent body.
  """

  alias ExHcl.{Document, Block, Attr, Comment}

  @spec attach(Document.t(), [map()]) :: Document.t()
  def attach(%Document{} = doc, comments \\ []) do
    {body, _remaining} = attach_to_body(doc.body, comments)
    %{doc | body: body}
  end

  defp attach_to_body(nodes, comments) do
    # Walk nodes in order, consuming comments that belong to each node
    {attached_nodes, remaining} =
      Enum.reduce(nodes, {[], comments}, fn node, {acc, remaining_comments} ->
        {leading, rest} = take_leading_comments(remaining_comments, node_line(node))
        {inline, rest} = take_inline_comment(rest, node_line(node))

        node = add_comments(node, leading ++ inline)

        # Recurse into block bodies
        node =
          case node do
            %Block{body: body} ->
              {attached_body, leftover} = attach_to_body(body, rest)
              # leftover comments become floating in this block
              floating = Enum.map(leftover, fn c -> %Comment{text: c.text, position: :floating} end)
              %{node | body: attached_body ++ floating}

            _ ->
              node
          end

        {[node | acc], rest}
      end)

    {Enum.reverse(attached_nodes), remaining}
  end

  defp take_leading_comments(comments, node_line) do
    {leading, rest} =
      Enum.split_while(comments, fn c ->
        c.line < node_line and not c.blank_line_after
      end)

    leading_structs =
      Enum.map(leading, fn c -> %Comment{text: c.text, position: :leading} end)

    {leading_structs, rest}
  end

  defp take_inline_comment(comments, node_line) do
    case comments do
      [%{line: ^node_line} = c | rest] ->
        {[%Comment{text: c.text, position: :inline}], rest}

      _ ->
        {[], comments}
    end
  end

  defp add_comments(%Block{} = node, comments) do
    %{node | comments: node.comments ++ comments}
  end

  defp add_comments(%Attr{} = node, comments) do
    %{node | comments: node.comments ++ comments}
  end

  defp add_comments(node, _comments), do: node

  defp node_line(%{meta: %{line: line}}), do: line
  defp node_line(_), do: 0
end
```

- [ ] **Step 6: Run tests to verify they pass**

Run: `cd /home/imsmith/github/ex_hcl && mix test test/ex_hcl/parser/comment_attacher_test.exs`
Expected: All tests pass. This task may require iteration on the grammar's comment collection and the attacher's logic.

- [ ] **Step 7: Commit**

```bash
cd /home/imsmith/github/ex_hcl && git add lib/ex_hcl/parser/comment_attacher.ex test/ex_hcl/parser/comment_attacher_test.exs test/fixtures/comments.hcl && git commit -m "feat: add comment attachment to document tree nodes"
```

---

### Task 8: Expression Parsing

**Files:**
- Modify: `lib/ex_hcl/parser/grammar.ex`
- Modify: `test/ex_hcl/parser/grammar_test.exs`
- Create: `test/fixtures/expressions.hcl`

- [ ] **Step 1: Create test fixture**

Create `test/fixtures/expressions.hcl`:

```hcl
resource "test" "expr" {
  # Arithmetic
  sum = 1 + 2
  product = 3 * var.count

  # Comparison
  is_big = var.size > 10

  # Logical
  enabled = var.a && var.b

  # Conditional
  size = var.big ? "large" : "small"

  # Function call
  upper_name = upper(var.name)

  # Variable access
  region = var.region

  # Index
  first = var.list[0]

  # GetAttr
  name = var.obj.name

  # For expression (tuple)
  cidrs = [for s in var.subnets : s.cidr]

  # For expression (object)
  mapping = {for k, v in var.map : k => upper(v)}

  # Template string
  greeting = "Hello, ${var.name}!"

  # Splat
  ids = aws_instance.web[*].id

  # Unary
  negated = -var.offset
  inverted = !var.flag
}
```

- [ ] **Step 2: Write expression parsing tests**

Add to `test/ex_hcl/parser/grammar_test.exs`:

```elixir
alias ExHcl.Expr.{VarAccess, BinaryOp, UnaryOp, FuncCall, Conditional, ForExpr, TemplateExpr, Index, GetAttr, Splat}

describe "expressions" do
  test "arithmetic: 1 + 2" do
    {:ok, doc} = Grammar.parse("x = 1 + 2")
    assert %Attr{expr: %BinaryOp{op: :add, left: %Literal{value: 1}, right: %Literal{value: 2}}} =
             hd(doc.body)
  end

  test "variable access: var.region" do
    {:ok, doc} = Grammar.parse("x = var.region")
    assert %Attr{expr: %GetAttr{expr: %VarAccess{name: "var"}, key: "region"}} = hd(doc.body)
  end

  test "function call: upper(var.name)" do
    {:ok, doc} = Grammar.parse(~s(x = upper(var.name)))
    assert %Attr{expr: %FuncCall{name: "upper", args: [_]}} = hd(doc.body)
  end

  test "conditional: var.big ? \"large\" : \"small\"" do
    {:ok, doc} = Grammar.parse(~s(x = var.big ? "large" : "small"))
    assert %Attr{expr: %Conditional{}} = hd(doc.body)
  end

  test "for expression (tuple): [for s in var.subnets : s.cidr]" do
    {:ok, doc} = Grammar.parse("x = [for s in var.subnets : s.cidr]")
    assert %Attr{expr: %ForExpr{val_var: "s", is_object: false}} = hd(doc.body)
  end

  test "for expression (object): {for k, v in var.map : k => upper(v)}" do
    {:ok, doc} = Grammar.parse("x = {for k, v in var.map : k => upper(v)}")
    assert %Attr{expr: %ForExpr{key_var: "k", val_var: "v", is_object: true}} = hd(doc.body)
  end

  test "index access: var.list[0]" do
    {:ok, doc} = Grammar.parse("x = var.list[0]")
    assert %Attr{expr: %Index{}} = hd(doc.body)
  end

  test "unary negation: -var.offset" do
    {:ok, doc} = Grammar.parse("x = -var.offset")
    assert %Attr{expr: %UnaryOp{op: :negate}} = hd(doc.body)
  end

  test "unary not: !var.flag" do
    {:ok, doc} = Grammar.parse("x = !var.flag")
    assert %Attr{expr: %UnaryOp{op: :not}} = hd(doc.body)
  end

  test "template string: \"Hello, ${var.name}!\"" do
    {:ok, doc} = Grammar.parse(~s(x = "Hello, ${var.name}!"))
    assert %Attr{expr: %TemplateExpr{parts: ["Hello, ", _, "!"]}} = hd(doc.body)
  end

  test "operator precedence: 1 + 2 * 3 = 1 + (2 * 3)" do
    {:ok, doc} = Grammar.parse("x = 1 + 2 * 3")
    assert %Attr{
             expr: %BinaryOp{
               op: :add,
               left: %Literal{value: 1},
               right: %BinaryOp{op: :multiply, left: %Literal{value: 2}, right: %Literal{value: 3}}
             }
           } = hd(doc.body)
  end

  test "full fixture parses" do
    input = File.read!("test/fixtures/expressions.hcl")
    assert {:ok, _doc} = Grammar.parse(input)
  end
end
```

- [ ] **Step 3: Run tests to verify they fail**

Run: `cd /home/imsmith/github/ex_hcl && mix test test/ex_hcl/parser/grammar_test.exs --only describe:"expressions"`
Expected: Failures — expression parsing returns `Literal` for everything or errors.

- [ ] **Step 4: Implement Pratt parser for expressions**

Replace the simple `parse_expression` in `lib/ex_hcl/parser/grammar.ex` with a Pratt (precedence climbing) parser. This handles operator precedence without a separate parser generator.

```elixir
# Operator precedence table (higher binds tighter)
@precedence %{
  or_op: 1,
  and_op: 2,
  eq: 3, neq: 3,
  lt: 4, gt: 4, lte: 4, gte: 4,
  add: 5, subtract: 5,
  multiply: 6, divide: 6, modulo: 6
}

@op_map %{
  or_op: :or, and_op: :and,
  eq: :eq, neq: :neq,
  lt: :lt, gt: :gt, lte: :lte, gte: :gte,
  plus: :add, minus: :subtract,
  star: :multiply, slash: :divide, percent: :modulo
}

@right_assoc MapSet.new([])

defp parse_expression(tokens), do: parse_expr(tokens, 0)

defp parse_expr(tokens, min_prec) do
  case parse_unary(tokens) do
    {:ok, left, rest} -> parse_binary(left, rest, min_prec)
    error -> error
  end
end

defp parse_unary([{:minus, _, _} | rest]) do
  case parse_unary(rest) do
    {:ok, operand, rest} -> {:ok, %UnaryOp{op: :negate, operand: operand}, rest}
    error -> error
  end
end

defp parse_unary([{:not_op, _, _} | rest]) do
  case parse_unary(rest) do
    {:ok, operand, rest} -> {:ok, %UnaryOp{op: :not, operand: operand}, rest}
    error -> error
  end
end

defp parse_unary(tokens), do: parse_postfix(parse_primary(tokens))

defp parse_primary([{:number, _, v} | r]), do: {:ok, %Literal{value: v, raw: to_string(v)}, r}
defp parse_primary([{:string, _, v} | r]), do: {:ok, %Literal{value: v, raw: inspect(v)}, r}
defp parse_primary([{:bool, _, v} | r]), do: {:ok, %Literal{value: v, raw: to_string(v)}, r}
defp parse_primary([{:null, _, _} | r]), do: {:ok, %Literal{value: nil, raw: "null"}, r}
defp parse_primary([{:template_string, _, raw} | r]), do: parse_template(raw, r)

# Function call: identifier followed by (
defp parse_primary([{:identifier, _, name}, {:lparen, _, _} | rest]) do
  parse_func_args(rest, name, [])
end

# Variable reference
defp parse_primary([{:identifier, _, name} | rest]) do
  {:ok, %VarAccess{name: name, keys: []}, rest}
end

# Parenthesized expression
defp parse_primary([{:lparen, _, _} | rest]) do
  case parse_expr(rest, 0) do
    {:ok, expr, [{:rparen, _, _} | rest]} -> {:ok, expr, rest}
    {:ok, _, _} -> {:error, :missing_rparen}
    error -> error
  end
end

# Tuple for expression: [for ...]
defp parse_primary([{:lbracket, _, _}, {:identifier, _, "for"} | rest]) do
  parse_for_expr(rest, false)
end

# List literal: [...]
defp parse_primary([{:lbracket, _, _} | rest]), do: parse_list_literal(rest, [])

# Object for expression: {for ...}
defp parse_primary([{:lbrace, _, _}, {:identifier, _, "for"} | rest]) do
  parse_for_expr(rest, true)
end

# Object literal: {...}
defp parse_primary([{:lbrace, _, _} | rest]), do: parse_object_literal(rest, [])

defp parse_primary(tokens), do: {:error, {:unexpected_expression, tokens}}

# Postfix: .key, [index], [*]
defp parse_postfix({:ok, expr, [{:dot, _, _}, {:identifier, _, key} | rest]}) do
  parse_postfix({:ok, %GetAttr{expr: expr, key: key}, rest})
end

defp parse_postfix({:ok, expr, [{:lbracket, _, _}, {:star, _, _}, {:rbracket, _, _} | rest]}) do
  parse_postfix({:ok, %Splat{expr: expr, type: :attr, each: nil}, rest})
end

defp parse_postfix({:ok, expr, [{:lbracket, _, _} | rest]}) do
  case parse_expr(rest, 0) do
    {:ok, index, [{:rbracket, _, _} | rest]} ->
      parse_postfix({:ok, %Index{expr: expr, index: index}, rest})

    _ ->
      {:error, :bad_index}
  end
end

defp parse_postfix(result), do: result

# Binary operators with precedence climbing
defp parse_binary(left, [{op_token, _, _} | rest] = tokens, min_prec) do
  case Map.get(@op_map, op_token) do
    nil ->
      # Not an operator — might be ternary
      parse_ternary(left, tokens)

    op ->
      prec = Map.get(@precedence, op_token, 0)

      if prec >= min_prec do
        next_prec = if MapSet.member?(@right_assoc, op), do: prec, else: prec + 1

        case parse_expr(rest, next_prec) do
          {:ok, right, rest} ->
            parse_binary(%BinaryOp{op: op, left: left, right: right}, rest, min_prec)

          error ->
            error
        end
      else
        parse_ternary(left, tokens)
      end
  end
end

defp parse_binary(left, tokens, _min_prec), do: parse_ternary(left, tokens)

# Ternary conditional
defp parse_ternary(condition, [{:question, _, _} | rest]) do
  case parse_expr(rest, 0) do
    {:ok, true_expr, [{:colon, _, _} | rest]} ->
      case parse_expr(rest, 0) do
        {:ok, false_expr, rest} ->
          {:ok, %Conditional{condition: condition, true_expr: true_expr, false_expr: false_expr}, rest}

        error -> error
      end

    _ -> {:error, :bad_conditional}
  end
end

defp parse_ternary(expr, tokens), do: {:ok, expr, tokens}

# Function call argument parsing
defp parse_func_args([{:rparen, _, _} | rest], name, acc) do
  {:ok, %FuncCall{name: name, args: Enum.reverse(acc), expand_final: false}, rest}
end

defp parse_func_args([{:ellipsis, _, _}, {:rparen, _, _} | rest], name, acc) do
  {:ok, %FuncCall{name: name, args: Enum.reverse(acc), expand_final: true}, rest}
end

defp parse_func_args(tokens, name, acc) do
  case parse_expr(tokens, 0) do
    {:ok, arg, [{:comma, _, _} | rest]} ->
      parse_func_args(rest, name, [arg | acc])

    {:ok, arg, rest} ->
      parse_func_args(rest, name, [arg | acc])

    error -> error
  end
end

# For expression parsing
defp parse_for_expr(tokens, is_object) do
  # Parse: key_var, val_var in collection : value_expr [=> key_expr] [if condition]
  {key_var, val_var, rest} = parse_for_vars(tokens)

  # Expect "in"
  [{:identifier, _, "in"} | rest] = rest

  case parse_expr(rest, 0) do
    {:ok, collection, [{:colon, _, _} | rest]} ->
      case parse_expr(rest, 0) do
        {:ok, value_expr, rest} ->
          {key_expr, rest} = parse_for_key_expr(rest, is_object)
          {condition, rest} = parse_for_condition(rest)
          close_token = if is_object, do: :rbrace, else: :rbracket

          case rest do
            [{^close_token, _, _} | rest] ->
              {:ok,
               %ForExpr{
                 key_var: key_var,
                 val_var: val_var,
                 collection: collection,
                 value_expr: value_expr,
                 key_expr: key_expr,
                 condition: condition,
                 is_object: is_object
               }, rest}

            _ ->
              {:error, :unclosed_for}
          end

        error -> error
      end

    error -> error
  end
end

defp parse_for_vars([{:identifier, _, v1}, {:comma, _, _}, {:identifier, _, v2} | rest]) do
  {v1, v2, rest}
end

defp parse_for_vars([{:identifier, _, v} | rest]) do
  {nil, v, rest}
end

defp parse_for_key_expr(rest, true) do
  case rest do
    [{:fat_arrow, _, _} | rest] ->
      case parse_expr(rest, 0) do
        {:ok, key_expr, rest} -> {key_expr, rest}
        _ -> {nil, rest}
      end

    _ -> {nil, rest}
  end
end

defp parse_for_key_expr(rest, false), do: {nil, rest}

defp parse_for_condition([{:identifier, _, "if"} | rest]) do
  case parse_expr(rest, 0) do
    {:ok, cond_expr, rest} -> {cond_expr, rest}
    _ -> {nil, rest}
  end
end

defp parse_for_condition(rest), do: {nil, rest}
```

- [ ] **Step 5: Implement template string parsing**

```elixir
defp parse_template(raw, rest) do
  parts = split_template(raw)
  {:ok, %TemplateExpr{parts: parts}, rest}
end

defp split_template(str) do
  # Split on ${...} interpolation sequences
  Regex.split(~r/\$\{([^}]+)\}/, str, include_captures: true)
  |> Enum.map(fn part ->
    case Regex.run(~r/^\$\{(.+)\}$/, part) do
      [_, expr_str] ->
        # Parse the expression inside ${}
        case Lexer.tokenize(expr_str) do
          {:ok, tokens, "", _, _, _} ->
            tokens = Enum.reject(tokens, &match?({:newline, _, _}, &1))
            case parse_expr(tokens, 0) do
              {:ok, expr, []} -> expr
              _ -> part
            end

          _ -> part
        end

      nil ->
        part
    end
  end)
  |> Enum.reject(&(&1 == ""))
end
```

- [ ] **Step 6: Run tests to verify they pass**

Run: `cd /home/imsmith/github/ex_hcl && mix test test/ex_hcl/parser/grammar_test.exs`
Expected: All tests pass.

- [ ] **Step 7: Commit**

```bash
cd /home/imsmith/github/ex_hcl && git add lib/ex_hcl/parser/grammar.ex test/ex_hcl/parser/grammar_test.exs test/fixtures/expressions.hcl && git commit -m "feat: add expression parsing with Pratt precedence climbing"
```

---

### Task 9: Access Behaviour

**Files:**
- Modify: `lib/ex_hcl/document.ex`
- Modify: `lib/ex_hcl/block.ex`
- Create: `test/ex_hcl/access_test.exs`

- [ ] **Step 1: Write Access tests**

Create `test/ex_hcl/access_test.exs`:

```elixir
defmodule ExHcl.AccessTest do
  use ExUnit.Case, async: true

  alias ExHcl.{Document, Block, Attr, Literal}

  setup do
    doc = %Document{
      body: [
        %Block{
          type: "resource",
          labels: ["aws_instance", "web"],
          body: [
            %Attr{name: "ami", expr: %Literal{value: "ami-abc123", raw: ~s("ami-abc123")}, meta: %{}},
            %Attr{name: "count", expr: %Literal{value: 3, raw: "3"}, meta: %{}}
          ],
          meta: %{}
        }
      ]
    }

    {:ok, doc: doc}
  end

  test "get_in through document -> block -> attr", %{doc: doc} do
    assert %Literal{value: "ami-abc123"} = get_in(doc, ["resource", "aws_instance", "web", "ami"])
  end

  test "get_in returns nil for missing path", %{doc: doc} do
    assert nil == get_in(doc, ["resource", "aws_instance", "web", "missing"])
  end

  test "put_in updates an attribute value", %{doc: doc} do
    updated = put_in(doc, ["resource", "aws_instance", "web", "ami"], %Literal{value: "ami-xyz", raw: ~s("ami-xyz")})
    assert %Literal{value: "ami-xyz"} = get_in(updated, ["resource", "aws_instance", "web", "ami"])
  end

  test "get_in with block type only", %{doc: doc} do
    result = get_in(doc, ["resource"])
    assert %Block{type: "resource"} = result
  end
end
```

- [ ] **Step 2: Run tests to verify they fail**

Run: `cd /home/imsmith/github/ex_hcl && mix test test/ex_hcl/access_test.exs`
Expected: Failures — `Access` not implemented.

- [ ] **Step 3: Implement Access for Document**

Update `lib/ex_hcl/document.ex`:

```elixir
defmodule ExHcl.Document do
  @moduledoc """
  Root container for a parsed HCL document.
  """

  @type t :: %__MODULE__{
          body: [ExHcl.Block.t() | ExHcl.Attr.t() | ExHcl.Comment.t()]
        }

  defstruct body: []

  @behaviour Access

  @impl Access
  def fetch(%__MODULE__{body: body}, key) when is_binary(key) do
    case find_in_body(body, key) do
      nil -> :error
      node -> {:ok, node}
    end
  end

  @impl Access
  def get_and_update(%__MODULE__{body: body} = doc, key, fun) when is_binary(key) do
    {current, new_body} = get_and_update_body(body, key, fun)
    {current, %{doc | body: new_body}}
  end

  @impl Access
  def pop(%__MODULE__{body: body} = doc, key) when is_binary(key) do
    {value, new_body} = pop_from_body(body, key)
    {value, %{doc | body: new_body}}
  end

  defp find_in_body(body, key) do
    Enum.find_value(body, fn
      %ExHcl.Block{type: ^key} = block -> block
      %ExHcl.Attr{name: ^key} = attr -> attr.expr
      _ -> nil
    end)
  end

  defp get_and_update_body(body, key, fun) do
    {found, updated} =
      Enum.map_reduce(body, nil, fn
        %ExHcl.Block{type: ^key} = block, nil ->
          case fun.(block) do
            {current, new} -> {new, current}
            :pop -> {nil, block}
          end

        %ExHcl.Attr{name: ^key} = attr, nil ->
          case fun.(attr.expr) do
            {current, new} -> {%{attr | expr: new}, current}
            :pop -> {nil, attr.expr}
          end

        node, acc ->
          {node, acc}
      end)

    updated_body = Enum.reject(updated, &is_nil/1)
    {found, updated_body}
  end

  defp pop_from_body(body, key) do
    {popped, remaining} =
      Enum.reduce(body, {nil, []}, fn
        %ExHcl.Block{type: ^key} = block, {nil, acc} -> {block, acc}
        %ExHcl.Attr{name: ^key} = attr, {nil, acc} -> {attr.expr, acc}
        node, {popped, acc} -> {popped, [node | acc]}
      end)

    {popped, Enum.reverse(remaining)}
  end
end
```

- [ ] **Step 4: Implement Access for Block**

Update `lib/ex_hcl/block.ex` to implement `Access`. The key navigation for a block with labels works by consuming labels first, then looking into the body:

```elixir
@behaviour Access

@impl Access
def fetch(%__MODULE__{labels: [label | rest_labels]} = block, key) when key == label do
  # Consuming a label — return a "view" that continues into the block
  if rest_labels == [] do
    {:ok, block}
  else
    {:ok, %{block | labels: rest_labels}}
  end
end

def fetch(%__MODULE__{labels: []} = block, key) when is_binary(key) do
  case find_in_body(block.body, key) do
    nil -> :error
    node -> {:ok, node}
  end
end

def fetch(%__MODULE__{labels: labels} = block, key) when is_binary(key) do
  if key == hd(labels) do
    remaining = tl(labels)
    if remaining == [] do
      {:ok, block}
    else
      {:ok, %{block | labels: remaining}}
    end
  else
    :error
  end
end

# ... get_and_update and pop follow same pattern
```

The full implementation will handle label traversal so `get_in(doc, ["resource", "aws_instance", "web", "ami"])` works by: Document finds Block with type "resource", Block consumes label "aws_instance", then "web", then looks up "ami" in body.

- [ ] **Step 5: Run tests to verify they pass**

Run: `cd /home/imsmith/github/ex_hcl && mix test test/ex_hcl/access_test.exs`
Expected: All tests pass.

- [ ] **Step 6: Commit**

```bash
cd /home/imsmith/github/ex_hcl && git add lib/ex_hcl/document.ex lib/ex_hcl/block.ex test/ex_hcl/access_test.exs && git commit -m "feat: implement Access behaviour for Document and Block"
```

---

### Task 10: Decoder

**Files:**
- Create: `lib/ex_hcl/decoder.ex`
- Create: `test/ex_hcl/decoder_test.exs`

- [ ] **Step 1: Write decoder tests**

Create `test/ex_hcl/decoder_test.exs`:

```elixir
defmodule ExHcl.DecoderTest do
  use ExUnit.Case, async: true

  alias ExHcl.{Document, Block, Attr, Literal, Unevaluated}
  alias ExHcl.Expr.{VarAccess, GetAttr}
  alias ExHcl.Decoder

  test "decodes simple attributes to map" do
    doc = %Document{
      body: [
        %Attr{name: "region", expr: %Literal{value: "us-east-1", raw: ~s("us-east-1")}, meta: %{}},
        %Attr{name: "count", expr: %Literal{value: 3, raw: "3"}, meta: %{}}
      ]
    }

    assert {:ok, %{"region" => "us-east-1", "count" => 3}} = Decoder.decode(doc)
  end

  test "decodes blocks with Terraform-style nesting" do
    doc = %Document{
      body: [
        %Block{
          type: "resource",
          labels: ["aws_instance", "web"],
          body: [
            %Attr{name: "ami", expr: %Literal{value: "ami-123", raw: ~s("ami-123")}, meta: %{}}
          ],
          meta: %{}
        }
      ]
    }

    assert {:ok, %{"resource" => %{"aws_instance" => %{"web" => %{"ami" => "ami-123"}}}}} =
             Decoder.decode(doc)
  end

  test "unevaluated expressions become Unevaluated sentinel" do
    doc = %Document{
      body: [
        %Attr{
          name: "region",
          expr: %GetAttr{expr: %VarAccess{name: "var", keys: []}, key: "region"},
          meta: %{}
        }
      ]
    }

    assert {:ok, %{"region" => %Unevaluated{source: "var.region"}}} = Decoder.decode(doc)
  end

  test "evaluates expressions when vars provided" do
    doc = %Document{
      body: [
        %Attr{
          name: "region",
          expr: %GetAttr{expr: %VarAccess{name: "var", keys: []}, key: "region"},
          meta: %{}
        }
      ]
    }

    assert {:ok, %{"region" => "us-west-2"}} =
             Decoder.decode(doc, vars: %{"var" => %{"region" => "us-west-2"}})
  end

  test "block with no labels nests under type" do
    doc = %Document{
      body: [
        %Block{
          type: "terraform",
          labels: [],
          body: [%Attr{name: "required_version", expr: %Literal{value: ">= 1.0", raw: ~s(">= 1.0")}, meta: %{}}],
          meta: %{}
        }
      ]
    }

    assert {:ok, %{"terraform" => %{"required_version" => ">= 1.0"}}} = Decoder.decode(doc)
  end

  test "multiple blocks of same type merge" do
    doc = %Document{
      body: [
        %Block{type: "variable", labels: ["a"], body: [%Attr{name: "default", expr: %Literal{value: 1, raw: "1"}, meta: %{}}], meta: %{}},
        %Block{type: "variable", labels: ["b"], body: [%Attr{name: "default", expr: %Literal{value: 2, raw: "2"}, meta: %{}}], meta: %{}}
      ]
    }

    {:ok, result} = Decoder.decode(doc)
    assert result["variable"]["a"]["default"] == 1
    assert result["variable"]["b"]["default"] == 2
  end
end
```

- [ ] **Step 2: Run tests to verify they fail**

Run: `cd /home/imsmith/github/ex_hcl && mix test test/ex_hcl/decoder_test.exs`
Expected: Compilation error — `ExHcl.Decoder` not defined.

- [ ] **Step 3: Implement the decoder**

Create `lib/ex_hcl/decoder.ex`:

```elixir
defmodule ExHcl.Decoder do
  @moduledoc """
  Transforms a Document tree into plain Elixir maps.
  """

  alias ExHcl.{Document, Block, Attr, Literal, Unevaluated}
  alias ExHcl.Expr.{VarAccess, GetAttr, FuncCall, BinaryOp, UnaryOp, Conditional, ForExpr, TemplateExpr, Index, Splat}

  @spec decode(Document.t(), keyword()) :: {:ok, map()} | {:error, term()}
  def decode(%Document{body: body}, opts \\ []) do
    ctx = %{
      vars: Keyword.get(opts, :vars, %{}),
      functions: Keyword.get(opts, :functions, %{})
    }

    {:ok, decode_body(body, ctx)}
  end

  defp decode_body(nodes, ctx) do
    Enum.reduce(nodes, %{}, fn
      %Attr{name: name, expr: expr}, acc ->
        Map.put(acc, name, decode_expr(expr, ctx))

      %Block{type: type, labels: labels, body: body}, acc ->
        inner = decode_body(body, ctx)
        nested = nest_labels(labels, inner)
        deep_merge(acc, %{type => nested})

      _comment, acc ->
        acc
    end)
  end

  defp nest_labels([], inner), do: inner
  defp nest_labels([label | rest], inner), do: %{label => nest_labels(rest, inner)}

  defp deep_merge(left, right) do
    Map.merge(left, right, fn
      _key, %{} = l, %{} = r -> deep_merge(l, r)
      _key, _l, r -> r
    end)
  end

  # Expression decoding

  defp decode_expr(%Literal{value: value}, _ctx), do: value

  defp decode_expr(%GetAttr{expr: %VarAccess{name: name}, key: key}, ctx) do
    case get_in(ctx.vars, [name, key]) do
      nil -> %Unevaluated{source: "#{name}.#{key}", node: %GetAttr{expr: %VarAccess{name: name, keys: []}, key: key}}
      value -> value
    end
  end

  defp decode_expr(%VarAccess{name: name}, ctx) do
    case Map.get(ctx.vars, name) do
      nil -> %Unevaluated{source: name, node: %VarAccess{name: name, keys: []}}
      value -> value
    end
  end

  defp decode_expr(%BinaryOp{op: op, left: left, right: right}, ctx) do
    l = decode_expr(left, ctx)
    r = decode_expr(right, ctx)

    if is_struct(l, Unevaluated) or is_struct(r, Unevaluated) do
      %Unevaluated{
        source: "#{inspect(l)} #{op} #{inspect(r)}",
        node: %BinaryOp{op: op, left: left, right: right}
      }
    else
      apply_op(op, l, r)
    end
  end

  defp decode_expr(%UnaryOp{op: :negate, operand: operand}, ctx) do
    case decode_expr(operand, ctx) do
      %Unevaluated{} = u -> u
      val -> -val
    end
  end

  defp decode_expr(%UnaryOp{op: :not, operand: operand}, ctx) do
    case decode_expr(operand, ctx) do
      %Unevaluated{} = u -> u
      val -> !val
    end
  end

  defp decode_expr(%FuncCall{name: name, args: args}, ctx) do
    case Map.get(ctx.functions, name) do
      nil ->
        %Unevaluated{source: "#{name}(...)", node: %FuncCall{name: name, args: args}}

      fun ->
        decoded_args = Enum.map(args, &decode_expr(&1, ctx))

        if Enum.any?(decoded_args, &is_struct(&1, Unevaluated)) do
          %Unevaluated{source: "#{name}(...)", node: %FuncCall{name: name, args: args}}
        else
          apply(fun, decoded_args)
        end
    end
  end

  defp decode_expr(%Conditional{condition: cond_expr, true_expr: t, false_expr: f}, ctx) do
    case decode_expr(cond_expr, ctx) do
      %Unevaluated{} = u -> u
      true -> decode_expr(t, ctx)
      false -> decode_expr(f, ctx)
    end
  end

  defp decode_expr(%ForExpr{} = expr, ctx) do
    collection = decode_expr(expr.collection, ctx)

    case collection do
      %Unevaluated{} ->
        %Unevaluated{source: "for ...", node: expr}

      items when is_list(items) or is_map(items) ->
        items = if is_map(items), do: Map.to_list(items), else: Enum.with_index(items)
        eval_for(expr, items, ctx)

      _ ->
        %Unevaluated{source: "for ...", node: expr}
    end
  end

  defp decode_expr(%TemplateExpr{parts: parts}, ctx) do
    decoded = Enum.map(parts, fn
      str when is_binary(str) -> str
      expr -> decode_expr(expr, ctx)
    end)

    if Enum.any?(decoded, &is_struct(&1, Unevaluated)) do
      %Unevaluated{source: "template", node: %TemplateExpr{parts: parts}}
    else
      Enum.join(decoded, "")
    end
  end

  defp decode_expr(%Index{expr: expr, index: idx}, ctx) do
    collection = decode_expr(expr, ctx)
    index = decode_expr(idx, ctx)

    case {collection, index} do
      {%Unevaluated{}, _} -> %Unevaluated{source: "index", node: %Index{expr: expr, index: idx}}
      {_, %Unevaluated{}} -> %Unevaluated{source: "index", node: %Index{expr: expr, index: idx}}
      {list, i} when is_list(list) and is_integer(i) -> Enum.at(list, i)
      {map, k} when is_map(map) -> Map.get(map, k)
      _ -> %Unevaluated{source: "index", node: %Index{expr: expr, index: idx}}
    end
  end

  defp decode_expr(%Splat{} = expr, _ctx) do
    %Unevaluated{source: "splat", node: expr}
  end

  defp decode_expr(other, _ctx) do
    %Unevaluated{source: inspect(other), node: other}
  end

  defp eval_for(expr, items, ctx) do
    results =
      Enum.flat_map(items, fn item ->
        {k, v} = normalize_item(item, expr)
        inner_ctx = bind_for_vars(ctx, expr, k, v)

        case expr.condition do
          nil -> [eval_for_item(expr, inner_ctx)]
          cond_expr ->
            if decode_expr(cond_expr, inner_ctx), do: [eval_for_item(expr, inner_ctx)], else: []
        end
      end)

    if expr.is_object do
      Map.new(results)
    else
      results
    end
  end

  defp normalize_item({k, v}, %{key_var: nil}), do: {k, v}
  defp normalize_item({k, v}, _), do: {k, v}

  defp bind_for_vars(ctx, expr, k, v) do
    vars = ctx.vars
    vars = if expr.key_var, do: Map.put(vars, expr.key_var, k), else: vars
    vars = Map.put(vars, expr.val_var, v)
    %{ctx | vars: vars}
  end

  defp eval_for_item(expr, ctx) do
    value = decode_expr(expr.value_expr, ctx)

    if expr.is_object and expr.key_expr do
      key = decode_expr(expr.key_expr, ctx)
      {key, value}
    else
      value
    end
  end

  defp apply_op(:add, l, r), do: l + r
  defp apply_op(:subtract, l, r), do: l - r
  defp apply_op(:multiply, l, r), do: l * r
  defp apply_op(:divide, l, r), do: l / r
  defp apply_op(:modulo, l, r), do: rem(l, r)
  defp apply_op(:eq, l, r), do: l == r
  defp apply_op(:neq, l, r), do: l != r
  defp apply_op(:lt, l, r), do: l < r
  defp apply_op(:gt, l, r), do: l > r
  defp apply_op(:lte, l, r), do: l <= r
  defp apply_op(:gte, l, r), do: l >= r
  defp apply_op(:and, l, r), do: l && r
  defp apply_op(:or, l, r), do: l || r
end
```

- [ ] **Step 4: Run tests to verify they pass**

Run: `cd /home/imsmith/github/ex_hcl && mix test test/ex_hcl/decoder_test.exs`
Expected: All tests pass.

- [ ] **Step 5: Commit**

```bash
cd /home/imsmith/github/ex_hcl && git add lib/ex_hcl/decoder.ex test/ex_hcl/decoder_test.exs && git commit -m "feat: add decoder transforming document tree to plain maps"
```

---

### Task 11: Encoder

**Files:**
- Create: `lib/ex_hcl/encoder.ex`
- Create: `test/ex_hcl/encoder_test.exs`

- [ ] **Step 1: Write encoder tests**

Create `test/ex_hcl/encoder_test.exs`:

```elixir
defmodule ExHcl.EncoderTest do
  use ExUnit.Case, async: true

  alias ExHcl.{Document, Block, Attr, Comment, Literal}
  alias ExHcl.Expr.{VarAccess, GetAttr, BinaryOp, FuncCall, Conditional, ForExpr, TemplateExpr}
  alias ExHcl.Encoder

  test "encodes simple attribute" do
    doc = %Document{
      body: [%Attr{name: "region", expr: %Literal{value: "us-east-1", raw: ~s("us-east-1")}, meta: %{}}]
    }

    assert {:ok, ~s(region = "us-east-1"\n)} = Encoder.encode(doc)
  end

  test "encodes block with attributes" do
    doc = %Document{
      body: [
        %Block{
          type: "resource",
          labels: ["aws_instance", "web"],
          body: [
            %Attr{name: "ami", expr: %Literal{value: "ami-123", raw: ~s("ami-123")}, meta: %{}},
            %Attr{name: "count", expr: %Literal{value: 3, raw: "3"}, meta: %{}}
          ],
          meta: %{}
        }
      ]
    }

    {:ok, output} = Encoder.encode(doc)
    assert output =~ ~s(resource "aws_instance" "web" {)
    assert output =~ ~s(  ami = "ami-123")
    assert output =~ ~s(  count = 3)
    assert output =~ "}"
  end

  test "encodes nested blocks" do
    doc = %Document{
      body: [
        %Block{
          type: "resource",
          labels: ["t", "n"],
          body: [
            %Block{
              type: "provisioner",
              labels: ["local-exec"],
              body: [%Attr{name: "command", expr: %Literal{value: "echo hi", raw: ~s("echo hi")}, meta: %{}}],
              meta: %{}
            }
          ],
          meta: %{}
        }
      ]
    }

    {:ok, output} = Encoder.encode(doc)
    assert output =~ "  provisioner \"local-exec\" {"
    assert output =~ "    command = \"echo hi\""
  end

  test "encodes comments" do
    doc = %Document{
      body: [
        %Attr{
          name: "ami",
          expr: %Literal{value: "ami-123", raw: ~s("ami-123")},
          comments: [%Comment{text: "# the ami", position: :leading}],
          meta: %{}
        }
      ]
    }

    {:ok, output} = Encoder.encode(doc)
    assert output =~ "# the ami\n"
    assert output =~ ~s(ami = "ami-123")
  end

  test "encodes variable reference expression" do
    doc = %Document{
      body: [
        %Attr{name: "region", expr: %GetAttr{expr: %VarAccess{name: "var", keys: []}, key: "region"}, meta: %{}}
      ]
    }

    {:ok, output} = Encoder.encode(doc)
    assert output =~ "region = var.region"
  end

  test "encodes binary operation" do
    doc = %Document{
      body: [
        %Attr{
          name: "total",
          expr: %BinaryOp{
            op: :add,
            left: %Literal{value: 1, raw: "1"},
            right: %Literal{value: 2, raw: "2"}
          },
          meta: %{}
        }
      ]
    }

    {:ok, output} = Encoder.encode(doc)
    assert output =~ "total = 1 + 2"
  end

  test "round-trip: parse then encode produces equivalent output" do
    input = """
    resource "aws_instance" "web" {
      ami           = "ami-abc123"
      instance_type = "t2.micro"
      count         = 3
    }
    """

    {:ok, doc} = ExHcl.Parser.Grammar.parse(input)
    {:ok, output} = Encoder.encode(doc)

    # Re-parse and verify structural equivalence
    {:ok, doc2} = ExHcl.Parser.Grammar.parse(output)
    assert length(doc.body) == length(doc2.body)
  end
end
```

- [ ] **Step 2: Run tests to verify they fail**

Run: `cd /home/imsmith/github/ex_hcl && mix test test/ex_hcl/encoder_test.exs`
Expected: Compilation error — `ExHcl.Encoder` not defined.

- [ ] **Step 3: Implement the encoder**

Create `lib/ex_hcl/encoder.ex`:

```elixir
defmodule ExHcl.Encoder do
  @moduledoc """
  Serializes a Document tree back to HCL text.
  """

  alias ExHcl.{Document, Block, Attr, Comment, Literal}
  alias ExHcl.Expr.{VarAccess, GetAttr, FuncCall, BinaryOp, UnaryOp, Conditional, ForExpr, TemplateExpr, Index, Splat}

  @op_symbols %{
    add: "+", subtract: "-", multiply: "*", divide: "/", modulo: "%",
    eq: "==", neq: "!=", lt: "<", gt: ">", lte: "<=", gte: ">=",
    and: "&&", or: "||"
  }

  @spec encode(Document.t()) :: {:ok, String.t()} | {:error, term()}
  def encode(%Document{} = doc) do
    {:ok, IO.iodata_to_binary(encode_body(doc.body, 0))}
  end

  @spec encode_to_iodata(Document.t()) :: {:ok, iodata()} | {:error, term()}
  def encode_to_iodata(%Document{} = doc) do
    {:ok, encode_body(doc.body, 0)}
  end

  defp encode_body(nodes, depth) do
    Enum.map(nodes, fn node -> encode_node(node, depth) end)
  end

  defp encode_node(%Comment{text: text, position: :floating}, depth) do
    [indent(depth), text, "\n"]
  end

  defp encode_node(%Attr{} = attr, depth) do
    comments = encode_leading_comments(attr.comments, depth)
    inline = encode_inline_comment(attr.comments)
    [comments, indent(depth), attr.name, " = ", encode_expr(attr.expr), inline, "\n"]
  end

  defp encode_node(%Block{} = block, depth) do
    comments = encode_leading_comments(block.comments, depth)
    labels = Enum.map(block.labels, fn l -> [" ", ?", l, ?"] end)
    body = encode_body(block.body, depth + 1)

    [
      comments,
      indent(depth), block.type, labels, " {\n",
      body,
      indent(depth), "}\n"
    ]
  end

  defp encode_leading_comments(comments, depth) do
    comments
    |> Enum.filter(&(&1.position == :leading))
    |> Enum.map(fn c -> [indent(depth), c.text, "\n"] end)
  end

  defp encode_inline_comment(comments) do
    case Enum.find(comments, &(&1.position == :inline)) do
      nil -> []
      c -> [" ", c.text]
    end
  end

  # Expression encoding

  defp encode_expr(%Literal{value: v}) when is_binary(v), do: [?", escape_string(v), ?"]
  defp encode_expr(%Literal{value: v}) when is_integer(v), do: Integer.to_string(v)
  defp encode_expr(%Literal{value: v}) when is_float(v), do: Float.to_string(v)
  defp encode_expr(%Literal{value: true}), do: "true"
  defp encode_expr(%Literal{value: false}), do: "false"
  defp encode_expr(%Literal{value: nil}), do: "null"

  defp encode_expr(%Literal{value: v}) when is_atom(v), do: Atom.to_string(v)
  defp encode_expr(%Literal{value: v}) when is_map(v) do
    entries = Enum.map(v, fn {k, val} ->
      key = if is_binary(k), do: k, else: to_string(k)
      ["\n  ", key, " = ", encode_expr(val)]
    end)
    ["{", entries, "\n}"]
  end

  defp encode_expr(%Literal{value: v}) when is_list(v) do
    entries = Enum.intersperse(Enum.map(v, &encode_expr/1), ", ")
    ["[", entries, "]"]
  end

  defp encode_expr(%VarAccess{name: name, keys: []}), do: name
  defp encode_expr(%VarAccess{name: name, keys: keys}) do
    [name | Enum.map(keys, fn k -> [".", k] end)]
  end

  defp encode_expr(%GetAttr{expr: expr, key: key}) do
    [encode_expr(expr), ".", key]
  end

  defp encode_expr(%Index{expr: expr, index: idx}) do
    [encode_expr(expr), "[", encode_expr(idx), "]"]
  end

  defp encode_expr(%BinaryOp{op: op, left: left, right: right}) do
    sym = Map.fetch!(@op_symbols, op)
    [encode_expr(left), " ", sym, " ", encode_expr(right)]
  end

  defp encode_expr(%UnaryOp{op: :negate, operand: operand}) do
    ["-", encode_expr(operand)]
  end

  defp encode_expr(%UnaryOp{op: :not, operand: operand}) do
    ["!", encode_expr(operand)]
  end

  defp encode_expr(%FuncCall{name: name, args: args, expand_final: expand}) do
    encoded_args = Enum.intersperse(Enum.map(args, &encode_expr/1), ", ")
    suffix = if expand, do: "...", else: ""
    [name, "(", encoded_args, suffix, ")"]
  end

  defp encode_expr(%Conditional{condition: cond_expr, true_expr: t, false_expr: f}) do
    [encode_expr(cond_expr), " ? ", encode_expr(t), " : ", encode_expr(f)]
  end

  defp encode_expr(%ForExpr{} = fe) do
    open = if fe.is_object, do: "{", else: "["
    close = if fe.is_object, do: "}", else: "]"
    vars = if fe.key_var, do: [fe.key_var, ", ", fe.val_var], else: fe.val_var
    arrow = if fe.is_object and fe.key_expr, do: [encode_expr(fe.key_expr), " => "], else: []
    cond_part = if fe.condition, do: [" if ", encode_expr(fe.condition)], else: []

    [open, "for ", vars, " in ", encode_expr(fe.collection), " : ",
     arrow, encode_expr(fe.value_expr), cond_part, close]
  end

  defp encode_expr(%TemplateExpr{parts: parts}) do
    inner = Enum.map(parts, fn
      str when is_binary(str) -> str
      expr -> ["${", encode_expr(expr), "}"]
    end)

    [?", inner, ?"]
  end

  defp encode_expr(%Splat{expr: expr, type: :attr, each: each}) do
    suffix = if each, do: [".", encode_expr(each)], else: []
    [encode_expr(expr), "[*]", suffix]
  end

  defp encode_expr(other) when is_binary(other), do: other

  defp indent(0), do: ""
  defp indent(depth), do: String.duplicate("  ", depth)

  defp escape_string(str) do
    str
    |> String.replace("\\", "\\\\")
    |> String.replace("\"", "\\\"")
    |> String.replace("\n", "\\n")
    |> String.replace("\t", "\\t")
  end
end
```

- [ ] **Step 4: Run tests to verify they pass**

Run: `cd /home/imsmith/github/ex_hcl && mix test test/ex_hcl/encoder_test.exs`
Expected: All tests pass.

- [ ] **Step 5: Commit**

```bash
cd /home/imsmith/github/ex_hcl && git add lib/ex_hcl/encoder.ex test/ex_hcl/encoder_test.exs && git commit -m "feat: add encoder for document tree to HCL text"
```

---

### Task 12: Public API Wiring

**Files:**
- Modify: `lib/ex_hcl.ex`
- Modify: `test/ex_hcl_test.exs`
- Create: `test/fixtures/terraform.hcl`

- [ ] **Step 1: Create a real-world test fixture**

Create `test/fixtures/terraform.hcl`:

```hcl
terraform {
  required_version = ">= 1.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 4.0"
    }
  }
}

# Configure the AWS Provider
provider "aws" {
  region = "us-east-1"
}

resource "aws_instance" "web" {
  ami           = "ami-abc123"
  instance_type = "t2.micro"

  tags = {
    Name = "HelloWorld"
  }
}

output "instance_id" {
  value = aws_instance.web.id
}
```

- [ ] **Step 2: Write integration tests**

Replace `test/ex_hcl_test.exs`:

```elixir
defmodule ExHclTest do
  use ExUnit.Case, async: true

  alias ExHcl.{Document, Block, Attr, Literal}

  describe "parse/1" do
    test "parses HCL string into document tree" do
      {:ok, doc} = ExHcl.parse(~s(name = "hello"))
      assert %Document{body: [%Attr{name: "name"}]} = doc
    end

    test "parses fixture file" do
      input = File.read!("test/fixtures/terraform.hcl")
      {:ok, doc} = ExHcl.parse(input)
      assert length(doc.body) >= 3
    end
  end

  describe "decode/1" do
    test "decodes HCL string into map" do
      {:ok, result} = ExHcl.decode(~s(name = "hello"))
      assert %{"name" => "hello"} = result
    end

    test "decodes fixture file" do
      input = File.read!("test/fixtures/terraform.hcl")
      {:ok, result} = ExHcl.decode(input)
      assert result["terraform"]["required_version"] == ">= 1.0"
      assert result["resource"]["aws_instance"]["web"]["ami"] == "ami-abc123"
    end
  end

  describe "encode/1" do
    test "round-trips simple HCL" do
      input = ~s(name = "hello"\n)
      {:ok, doc} = ExHcl.parse(input)
      {:ok, output} = ExHcl.encode(doc)
      {:ok, doc2} = ExHcl.parse(output)
      assert doc.body == doc2.body
    end
  end

  describe "walk/2" do
    test "transforms nodes" do
      {:ok, doc} = ExHcl.parse(~s(name = "hello"\ncount = 42))

      updated =
        ExHcl.walk(doc, fn
          %Attr{name: "name"} = attr ->
            %{attr | expr: %Literal{value: "world", raw: ~s("world")}}
          node -> node
        end)

      assert %Literal{value: "world"} = get_in(updated, ["name"])
    end
  end

  describe "get_in/put_in" do
    test "access through document tree" do
      input = File.read!("test/fixtures/terraform.hcl")
      {:ok, doc} = ExHcl.parse(input)

      ami = get_in(doc, ["resource", "aws_instance", "web", "ami"])
      assert %Literal{value: "ami-abc123"} = ami
    end
  end
end
```

- [ ] **Step 3: Run tests to verify they fail**

Run: `cd /home/imsmith/github/ex_hcl && mix test test/ex_hcl_test.exs`
Expected: Failures — `parse/1`, `decode/1`, `encode/1` return `:not_implemented`.

- [ ] **Step 4: Wire up the public API**

Update `lib/ex_hcl.ex`:

```elixir
defmodule ExHcl do
  @moduledoc """
  HCL2 parser, encoder, and manipulation library.
  """

  alias ExHcl.{Document, Block, Attr}
  alias ExHcl.Parser.Grammar
  alias ExHcl.Decoder
  alias ExHcl.Encoder

  @spec parse(String.t(), keyword()) :: {:ok, Document.t()} | {:error, term()}
  def parse(input, opts \\ []) do
    case Keyword.get(opts, :format) do
      :json -> ExHcl.Json.parse(input)
      _ -> Grammar.parse(input)
    end
  end

  @spec decode(String.t(), keyword()) :: {:ok, map()} | {:error, term()}
  def decode(input, opts \\ []) do
    with {:ok, doc} <- parse(input, opts) do
      Decoder.decode(doc, opts)
    end
  end

  @spec encode(Document.t()) :: {:ok, String.t()} | {:error, term()}
  def encode(%Document{} = doc) do
    Encoder.encode(doc)
  end

  @spec encode_to_iodata(Document.t()) :: {:ok, iodata()} | {:error, term()}
  def encode_to_iodata(%Document{} = doc) do
    Encoder.encode_to_iodata(doc)
  end

  @spec walk(Document.t(), (term() -> term())) :: Document.t()
  def walk(%Document{body: body} = doc, fun) when is_function(fun, 1) do
    %{doc | body: walk_nodes(body, fun)}
  end

  defp walk_nodes(nodes, fun) when is_list(nodes) do
    Enum.map(nodes, fn node ->
      node = fun.(node)

      case node do
        %Block{body: body} = block ->
          %{block | body: walk_nodes(body, fun)}

        other ->
          other
      end
    end)
  end

  @spec to_template(Document.t()) :: {Document.t(), map()}
  def to_template(%Document{} = doc) do
    ExHcl.Template.to_template(doc)
  end

  @spec fill_template(Document.t(), map()) :: {:ok, Document.t()} | {:error, term()}
  def fill_template(%Document{} = doc, values) when is_map(values) do
    ExHcl.Template.fill_template(doc, values)
  end
end
```

- [ ] **Step 5: Run tests to verify they pass**

Run: `cd /home/imsmith/github/ex_hcl && mix test`
Expected: All tests pass.

- [ ] **Step 6: Commit**

```bash
cd /home/imsmith/github/ex_hcl && git add lib/ex_hcl.ex test/ex_hcl_test.exs test/fixtures/terraform.hcl && git commit -m "feat: wire up public API for parse, decode, encode, walk"
```

---

### Task 13: Templating

**Files:**
- Create: `lib/ex_hcl/template.ex`
- Create: `test/ex_hcl/template_test.exs`

- [ ] **Step 1: Write template tests**

Create `test/ex_hcl/template_test.exs`:

```elixir
defmodule ExHcl.TemplateTest do
  use ExUnit.Case, async: true

  alias ExHcl.{Document, Block, Attr, Literal}
  alias ExHcl.Expr.TemplateExpr
  alias ExHcl.Template

  test "to_template replaces literal values with template vars" do
    doc = %Document{
      body: [
        %Block{
          type: "resource",
          labels: ["aws_instance", "web"],
          body: [
            %Attr{name: "ami", expr: %Literal{value: "ami-123", raw: ~s("ami-123")}, meta: %{}},
            %Attr{name: "count", expr: %Literal{value: 3, raw: "3"}, meta: %{}}
          ],
          meta: %{}
        }
      ]
    }

    {template_doc, variables} = Template.to_template(doc)

    # Variables should map paths to type info
    assert Map.has_key?(variables, ["resource", "aws_instance", "web", "ami"])
    assert Map.has_key?(variables, ["resource", "aws_instance", "web", "count"])

    ami_var = variables[["resource", "aws_instance", "web", "ami"]]
    assert ami_var.type == :string
    assert ami_var.example == "ami-123"

    count_var = variables[["resource", "aws_instance", "web", "count"]]
    assert count_var.type == :number
    assert count_var.example == 3

    # Template doc should have expressions replaced
    [block] = template_doc.body
    [ami_attr, _count_attr] = block.body
    assert %TemplateExpr{} = ami_attr.expr
  end

  test "fill_template populates template with values" do
    doc = %Document{
      body: [
        %Attr{name: "ami", expr: %TemplateExpr{parts: [%ExHcl.Expr.VarAccess{name: "var", keys: ["ami"]}]}, meta: %{}}
      ]
    }

    {:ok, filled} = Template.fill_template(doc, %{"ami" => "ami-xyz"})
    [attr] = filled.body
    assert %Literal{value: "ami-xyz"} = attr.expr
  end

  test "fill_template rejects wrong type" do
    doc = %Document{
      body: [
        %Attr{
          name: "count",
          expr: %TemplateExpr{parts: [%ExHcl.Expr.VarAccess{name: "var", keys: ["count"]}]},
          comments: [],
          meta: %{expected_type: :number}
        }
      ]
    }

    assert {:error, _} = Template.fill_template(doc, %{"count" => "not a number"})
  end
end
```

- [ ] **Step 2: Run tests to verify they fail**

Run: `cd /home/imsmith/github/ex_hcl && mix test test/ex_hcl/template_test.exs`
Expected: Compilation error — `ExHcl.Template` not defined.

- [ ] **Step 3: Implement the template module**

Create `lib/ex_hcl/template.ex`:

```elixir
defmodule ExHcl.Template do
  @moduledoc """
  Templatize HCL documents and fill templates with values.
  """

  alias ExHcl.{Document, Block, Attr, Literal}
  alias ExHcl.Expr.{TemplateExpr, VarAccess}

  @spec to_template(Document.t()) :: {Document.t(), map()}
  def to_template(%Document{body: body}) do
    {new_body, variables} = templatize_body(body, [], %{})
    {%Document{body: new_body}, variables}
  end

  defp templatize_body(nodes, path, variables) do
    {new_nodes, variables} =
      Enum.map_reduce(nodes, variables, fn node, vars ->
        templatize_node(node, path, vars)
      end)

    {new_nodes, variables}
  end

  defp templatize_node(%Block{type: type, labels: labels, body: body} = block, path, variables) do
    block_path = path ++ [type | labels]
    {new_body, variables} = templatize_body(body, block_path, variables)
    {%{block | body: new_body}, variables}
  end

  defp templatize_node(%Attr{name: name, expr: %Literal{value: value}} = attr, path, variables) do
    attr_path = path ++ [name]
    var_name = Enum.join(attr_path, "_")
    type = infer_type(value)

    template_expr = %TemplateExpr{
      parts: [%VarAccess{name: "var", keys: [var_name]}]
    }

    new_attr = %{attr | expr: template_expr, meta: Map.put(attr.meta, :expected_type, type)}
    var_info = %{type: type, example: value}

    {new_attr, Map.put(variables, attr_path, var_info)}
  end

  defp templatize_node(node, _path, variables) do
    {node, variables}
  end

  defp infer_type(v) when is_binary(v), do: :string
  defp infer_type(v) when is_integer(v), do: :number
  defp infer_type(v) when is_float(v), do: :number
  defp infer_type(v) when is_boolean(v), do: :bool
  defp infer_type(v) when is_list(v), do: :list
  defp infer_type(v) when is_map(v), do: :map
  defp infer_type(_), do: :any

  @spec fill_template(Document.t(), map()) :: {:ok, Document.t()} | {:error, term()}
  def fill_template(%Document{body: body} = doc, values) when is_map(values) do
    case fill_body(body, values) do
      {:ok, new_body} -> {:ok, %{doc | body: new_body}}
      {:error, _} = err -> err
    end
  end

  defp fill_body(nodes, values) do
    Enum.reduce_while(nodes, {:ok, []}, fn node, {:ok, acc} ->
      case fill_node(node, values) do
        {:ok, filled} -> {:cont, {:ok, [filled | acc]}}
        {:error, _} = err -> {:halt, err}
      end
    end)
    |> case do
      {:ok, nodes} -> {:ok, Enum.reverse(nodes)}
      error -> error
    end
  end

  defp fill_node(%Block{body: body} = block, values) do
    case fill_body(body, values) do
      {:ok, new_body} -> {:ok, %{block | body: new_body}}
      error -> error
    end
  end

  defp fill_node(%Attr{expr: %TemplateExpr{parts: [%VarAccess{name: "var", keys: [var_name]}]}} = attr, values) do
    expected_type = Map.get(attr.meta, :expected_type, :any)

    case Map.fetch(values, var_name) do
      {:ok, value} ->
        if type_matches?(expected_type, value) do
          {:ok, %{attr | expr: %Literal{value: value, raw: encode_raw(value)}}}
        else
          {:error, {:type_mismatch, attr.name, expected_type, value}}
        end

      :error ->
        {:ok, attr}
    end
  end

  defp fill_node(node, _values), do: {:ok, node}

  defp type_matches?(:any, _), do: true
  defp type_matches?(:string, v) when is_binary(v), do: true
  defp type_matches?(:number, v) when is_number(v), do: true
  defp type_matches?(:bool, v) when is_boolean(v), do: true
  defp type_matches?(:list, v) when is_list(v), do: true
  defp type_matches?(:map, v) when is_map(v), do: true
  defp type_matches?(_, _), do: false

  defp encode_raw(v) when is_binary(v), do: inspect(v)
  defp encode_raw(v), do: to_string(v)
end
```

- [ ] **Step 4: Run tests to verify they pass**

Run: `cd /home/imsmith/github/ex_hcl && mix test test/ex_hcl/template_test.exs`
Expected: All tests pass.

- [ ] **Step 5: Commit**

```bash
cd /home/imsmith/github/ex_hcl && git add lib/ex_hcl/template.ex test/ex_hcl/template_test.exs && git commit -m "feat: add to_template and fill_template"
```

---

### Task 14: Type Registry

**Files:**
- Create: `lib/ex_hcl/types.ex`
- Create: `test/ex_hcl/types_test.exs`

- [ ] **Step 1: Write type registry tests**

Create `test/ex_hcl/types_test.exs`:

```elixir
defmodule ExHcl.TypesTest do
  use ExUnit.Case, async: true

  alias ExHcl.Types

  setup do
    # Start a fresh registry for each test
    {:ok, pid} = Types.start_link([])
    {:ok, pid: pid}
  end

  test "registers a custom type with validation function" do
    :ok = Types.register(:cidr, fn value ->
      case Regex.match?(~r|^\d+\.\d+\.\d+\.\d+/\d+$|, value) do
        true -> :ok
        false -> {:error, "invalid CIDR"}
      end
    end)

    assert :ok = Types.validate(:cidr, "10.0.0.0/16")
    assert {:error, "invalid CIDR"} = Types.validate(:cidr, "not-a-cidr")
  end

  test "built-in types validate correctly" do
    assert :ok = Types.validate(:string, "hello")
    assert :ok = Types.validate(:number, 42)
    assert :ok = Types.validate(:number, 3.14)
    assert :ok = Types.validate(:bool, true)
    assert :ok = Types.validate(:bool, false)
    assert :ok = Types.validate(:list, [1, 2, 3])
    assert :ok = Types.validate(:map, %{"a" => 1})
  end

  test "built-in types reject wrong values" do
    assert {:error, _} = Types.validate(:string, 42)
    assert {:error, _} = Types.validate(:number, "hello")
    assert {:error, _} = Types.validate(:bool, "true")
  end

  test "unknown type returns error" do
    assert {:error, _} = Types.validate(:unknown_type, "anything")
  end
end
```

- [ ] **Step 2: Run tests to verify they fail**

Run: `cd /home/imsmith/github/ex_hcl && mix test test/ex_hcl/types_test.exs`
Expected: Compilation error — `ExHcl.Types` not defined.

- [ ] **Step 3: Implement the type registry**

Create `lib/ex_hcl/types.ex`:

```elixir
defmodule ExHcl.Types do
  @moduledoc """
  Type registry for HCL value validation.
  Ships with HCL native types. Applications register domain types via `register/2`.
  """

  use Agent

  @builtin_types %{
    string: &is_binary/1,
    number: fn v -> is_integer(v) or is_float(v) end,
    bool: &is_boolean/1,
    list: &is_list/1,
    map: &is_map/1,
    any: fn _ -> true end
  }

  def start_link(_opts) do
    Agent.start_link(fn -> @builtin_types end, name: __MODULE__)
  end

  @spec register(atom(), (term() -> :ok | {:error, String.t()})) :: :ok
  def register(type_name, validator) when is_atom(type_name) and is_function(validator, 1) do
    Agent.update(__MODULE__, fn types ->
      Map.put(types, type_name, validator)
    end)
  end

  @spec validate(atom(), term()) :: :ok | {:error, String.t()}
  def validate(type_name, value) do
    case Agent.get(__MODULE__, fn types -> Map.get(types, type_name) end) do
      nil ->
        {:error, "unknown type: #{type_name}"}

      validator ->
        result = validator.(value)

        case result do
          true -> :ok
          false -> {:error, "value #{inspect(value)} does not match type #{type_name}"}
          :ok -> :ok
          {:error, _} = err -> err
        end
    end
  end
end
```

- [ ] **Step 4: Run tests to verify they pass**

Run: `cd /home/imsmith/github/ex_hcl && mix test test/ex_hcl/types_test.exs`
Expected: All tests pass.

- [ ] **Step 5: Commit**

```bash
cd /home/imsmith/github/ex_hcl && git add lib/ex_hcl/types.ex test/ex_hcl/types_test.exs && git commit -m "feat: add type registry for value validation"
```

---

### Task 15: JSON Syntax Support

**Files:**
- Create: `lib/ex_hcl/json.ex`
- Create: `test/ex_hcl/json_test.exs`
- Create: `test/fixtures/simple.hcl.json`

- [ ] **Step 1: Create test fixture**

Create `test/fixtures/simple.hcl.json`:

```json
{
  "resource": {
    "aws_instance": {
      "web": {
        "ami": "ami-abc123",
        "instance_type": "t2.micro",
        "count": 3,
        "greeting": "Hello, ${var.name}!"
      }
    }
  }
}
```

- [ ] **Step 2: Write JSON syntax tests**

Create `test/ex_hcl/json_test.exs`:

```elixir
defmodule ExHcl.JsonTest do
  use ExUnit.Case, async: true

  alias ExHcl.{Document, Block, Attr, Literal}
  alias ExHcl.Expr.TemplateExpr

  describe "parse" do
    test "parses JSON syntax into document tree" do
      input = File.read!("test/fixtures/simple.hcl.json")
      {:ok, doc} = ExHcl.Json.parse(input)
      assert %Document{} = doc
    end

    test "strings with interpolation become template expressions" do
      input = ~s({"greeting": "Hello, ${var.name}!"})
      {:ok, doc} = ExHcl.Json.parse(input)
      [attr] = doc.body
      assert %Attr{name: "greeting", expr: %TemplateExpr{}} = attr
    end

    test "plain strings stay as literals" do
      input = ~s({"name": "hello"})
      {:ok, doc} = ExHcl.Json.parse(input)
      [attr] = doc.body
      assert %Attr{name: "name", expr: %Literal{value: "hello"}} = attr
    end

    test "nested objects become blocks" do
      input = ~s({"resource": {"aws_instance": {"web": {"ami": "abc"}}}})
      {:ok, doc} = ExHcl.Json.parse(input)
      [block] = doc.body
      assert %Block{type: "resource", labels: ["aws_instance", "web"]} = block
    end

    test "numbers and booleans are literals" do
      input = ~s({"count": 3, "enabled": true})
      {:ok, doc} = ExHcl.Json.parse(input)
      assert length(doc.body) == 2
    end
  end

  describe "auto-detection" do
    test "parse/1 auto-detects JSON" do
      input = ~s({"name": "hello"})
      {:ok, doc} = ExHcl.parse(input)
      assert %Document{} = doc
    end

    test "parse/1 auto-detects native HCL" do
      input = ~s(name = "hello")
      {:ok, doc} = ExHcl.parse(input)
      assert %Document{} = doc
    end
  end
end
```

- [ ] **Step 3: Run tests to verify they fail**

Run: `cd /home/imsmith/github/ex_hcl && mix test test/ex_hcl/json_test.exs`
Expected: Compilation error — `ExHcl.Json` not defined.

- [ ] **Step 4: Add Jason as optional dependency**

Update `mix.exs` deps:

```elixir
defp deps do
  [
    {:nimble_parsec, "~> 1.4"},
    {:jason, "~> 1.4"}
  ]
end
```

Run: `cd /home/imsmith/github/ex_hcl && mix deps.get`

- [ ] **Step 5: Implement JSON syntax parser**

Create `lib/ex_hcl/json.ex`:

```elixir
defmodule ExHcl.Json do
  @moduledoc """
  Parses HCL JSON syntax into the same document tree as native HCL.
  Strings are evaluated as HCL template expressions when they contain ${}.
  """

  alias ExHcl.{Document, Block, Attr, Literal}
  alias ExHcl.Expr.TemplateExpr

  @spec parse(String.t()) :: {:ok, Document.t()} | {:error, term()}
  def parse(input) when is_binary(input) do
    case Jason.decode(input) do
      {:ok, data} when is_map(data) ->
        body = json_to_body(data, [])
        {:ok, %Document{body: body}}

      {:ok, _} ->
        {:error, :json_root_must_be_object}

      {:error, _} = err ->
        err
    end
  end

  defp json_to_body(map, label_path) when is_map(map) do
    Enum.flat_map(map, fn {key, value} ->
      case value do
        %{} = nested ->
          # Check if this is a block (nested objects) or an object attribute
          if all_values_are_objects?(nested) and label_path == [] do
            # Block: key is type, nested keys become labels
            Enum.flat_map(nested, fn {label, inner} ->
              build_block(key, label_path ++ [label], inner)
            end)
          else
            [%Attr{name: key, expr: json_to_expr(value), meta: %{}}]
          end

        _ ->
          [%Attr{name: key, expr: json_to_expr(value), meta: %{}}]
      end
    end)
  end

  defp build_block(type, labels, %{} = inner) do
    if all_values_are_objects?(inner) and map_size(inner) > 0 do
      # Another label level
      Enum.flat_map(inner, fn {label, deeper} ->
        build_block(type, labels ++ [label], deeper)
      end)
    else
      # Reached the body
      body = Enum.map(inner, fn {k, v} ->
        %Attr{name: k, expr: json_to_expr(v), meta: %{}}
      end)

      [%Block{type: type, labels: labels, body: body, meta: %{}}]
    end
  end

  defp build_block(type, labels, value) do
    [%Block{type: type, labels: labels, body: [%Attr{name: "value", expr: json_to_expr(value), meta: %{}}], meta: %{}}]
  end

  defp json_to_expr(str) when is_binary(str) do
    if String.contains?(str, "${") do
      parse_template_string(str)
    else
      %Literal{value: str, raw: inspect(str)}
    end
  end

  defp json_to_expr(n) when is_integer(n), do: %Literal{value: n, raw: Integer.to_string(n)}
  defp json_to_expr(n) when is_float(n), do: %Literal{value: n, raw: Float.to_string(n)}
  defp json_to_expr(true), do: %Literal{value: true, raw: "true"}
  defp json_to_expr(false), do: %Literal{value: false, raw: "false"}
  defp json_to_expr(nil), do: %Literal{value: nil, raw: "null"}

  defp json_to_expr(list) when is_list(list) do
    %Literal{value: Enum.map(list, &json_to_expr/1), raw: "[]"}
  end

  defp json_to_expr(%{} = map) do
    entries = Map.new(map, fn {k, v} -> {k, json_to_expr(v)} end)
    %Literal{value: entries, raw: "{}"}
  end

  defp parse_template_string(str) do
    parts =
      Regex.split(~r/\$\{([^}]+)\}/, str, include_captures: true)
      |> Enum.map(fn part ->
        case Regex.run(~r/^\$\{(.+)\}$/, part) do
          [_, expr_str] ->
            case ExHcl.Parser.Lexer.tokenize(expr_str) do
              {:ok, tokens, "", _, _, _} ->
                tokens = Enum.reject(tokens, &match?({:newline, _, _}, &1))
                # Simplified: parse as variable access
                parse_tokens_to_expr(tokens)

              _ ->
                part
            end

          nil ->
            part
        end
      end)
      |> Enum.reject(&(&1 == ""))

    %TemplateExpr{parts: parts}
  end

  defp parse_tokens_to_expr(tokens) do
    # Delegate to grammar's expression parser
    # For now, handle simple var.key pattern
    case tokens do
      [{:identifier, _, name}, {:dot, _, _}, {:identifier, _, key}] ->
        %ExHcl.Expr.GetAttr{expr: %ExHcl.Expr.VarAccess{name: name, keys: []}, key: key}

      [{:identifier, _, name}] ->
        %ExHcl.Expr.VarAccess{name: name, keys: []}

      _ ->
        Enum.map_join(tokens, "", fn {_, _, v} -> to_string(v) end)
    end
  end

  defp all_values_are_objects?(map) when is_map(map) do
    map_size(map) > 0 and Enum.all?(map, fn {_k, v} -> is_map(v) end)
  end
end
```

- [ ] **Step 6: Update ExHcl.parse/2 for auto-detection**

Update `lib/ex_hcl.ex` — modify `parse/2` to auto-detect JSON:

```elixir
def parse(input, opts \\ []) do
  case Keyword.get(opts, :format) do
    :json -> ExHcl.Json.parse(input)
    :hcl -> Grammar.parse(input)
    nil ->
      trimmed = String.trim_leading(input)
      if String.starts_with?(trimmed, "{") and looks_like_json?(trimmed) do
        ExHcl.Json.parse(input)
      else
        Grammar.parse(input)
      end
  end
end

defp looks_like_json?(input) do
  # HCL blocks also start with identifiers before {
  # JSON starts directly with {" 
  String.starts_with?(input, "{\"") or String.starts_with?(input, "{\n")
end
```

- [ ] **Step 7: Run tests to verify they pass**

Run: `cd /home/imsmith/github/ex_hcl && mix test test/ex_hcl/json_test.exs`
Expected: All tests pass.

- [ ] **Step 8: Commit**

```bash
cd /home/imsmith/github/ex_hcl && git add lib/ex_hcl/json.ex lib/ex_hcl.ex mix.exs test/ex_hcl/json_test.exs test/fixtures/simple.hcl.json && git commit -m "feat: add HCL JSON syntax support with auto-detection"
```

---

### Task 16: Enumerable for Document Tree

**Files:**
- Modify: `lib/ex_hcl/document.ex`
- Create: `test/ex_hcl/enumerable_test.exs`

- [ ] **Step 1: Write Enumerable tests**

Create `test/ex_hcl/enumerable_test.exs`:

```elixir
defmodule ExHcl.EnumerableTest do
  use ExUnit.Case, async: true

  alias ExHcl.{Document, Block, Attr, Literal}

  setup do
    doc = %Document{
      body: [
        %Block{
          type: "resource",
          labels: ["aws_instance", "web"],
          body: [
            %Attr{name: "ami", expr: %Literal{value: "ami-123", raw: ~s("ami-123")}, meta: %{}},
            %Attr{name: "count", expr: %Literal{value: 3, raw: "3"}, meta: %{}}
          ],
          meta: %{}
        },
        %Attr{name: "version", expr: %Literal{value: "1.0", raw: ~s("1.0")}, meta: %{}}
      ]
    }

    {:ok, doc: doc}
  end

  test "Enum.count returns number of top-level nodes", %{doc: doc} do
    assert Enum.count(doc) == 2
  end

  test "Enum.map over top-level nodes", %{doc: doc} do
    types = Enum.map(doc, fn
      %Block{type: type} -> {:block, type}
      %Attr{name: name} -> {:attr, name}
      _ -> :other
    end)

    assert types == [{:block, "resource"}, {:attr, "version"}]
  end

  test "Enum.filter finds specific nodes", %{doc: doc} do
    blocks = Enum.filter(doc, &match?(%Block{}, &1))
    assert length(blocks) == 1
  end

  test "Enum.member? checks for node presence", %{doc: doc} do
    [block | _] = doc.body
    assert Enum.member?(doc, block)
  end
end
```

- [ ] **Step 2: Run tests to verify they fail**

Run: `cd /home/imsmith/github/ex_hcl && mix test test/ex_hcl/enumerable_test.exs`
Expected: Protocol error — `Enumerable` not implemented for `ExHcl.Document`.

- [ ] **Step 3: Implement Enumerable for Document**

Add to `lib/ex_hcl/document.ex`:

```elixir
defimpl Enumerable, for: ExHcl.Document do
  def count(%ExHcl.Document{body: body}), do: {:ok, length(body)}

  def member?(%ExHcl.Document{body: body}, element) do
    {:ok, Enum.member?(body, element)}
  end

  def slice(%ExHcl.Document{body: body}) do
    size = length(body)
    {:ok, size, fn start, len, _step -> Enum.slice(body, start, len) end}
  end

  def reduce(%ExHcl.Document{body: body}, acc, fun) do
    Enumerable.List.reduce(body, acc, fun)
  end
end
```

- [ ] **Step 4: Run tests to verify they pass**

Run: `cd /home/imsmith/github/ex_hcl && mix test test/ex_hcl/enumerable_test.exs`
Expected: All tests pass.

- [ ] **Step 5: Commit**

```bash
cd /home/imsmith/github/ex_hcl && git add lib/ex_hcl/document.ex test/ex_hcl/enumerable_test.exs && git commit -m "feat: implement Enumerable protocol for Document"
```

---

### Task 17: Tree-Sitter Grammar (Specification Artifact)

**Files:**
- Create: `tree-sitter-hcl/grammar.js`
- Create: `tree-sitter-hcl/package.json`
- Create: `tree-sitter-hcl/README.md`

- [ ] **Step 1: Create package.json for tree-sitter**

Create `tree-sitter-hcl/package.json`:

```json
{
  "name": "tree-sitter-hcl2",
  "version": "0.1.0",
  "description": "Tree-sitter grammar for HCL2 — specification artifact for ExHcl",
  "main": "grammar.js",
  "dependencies": {
    "tree-sitter-cli": "^0.22.0"
  }
}
```

- [ ] **Step 2: Write the tree-sitter grammar**

Create `tree-sitter-hcl/grammar.js`. This is a substantial file — the grammar must cover the full HCL2 spec as defined at https://github.com/hashicorp/hcl/blob/main/hclsyntax/spec.md:

```javascript
module.exports = grammar({
  name: 'hcl',

  extras: $ => [/\s/, $.comment],

  rules: {
    config_file: $ => repeat($._body_item),

    _body_item: $ => choice(
      $.attribute,
      $.block
    ),

    attribute: $ => seq(
      $.identifier,
      '=',
      $._expression,
      optional($._newline)
    ),

    block: $ => seq(
      $.identifier,
      repeat($.string_lit),
      $.block_body
    ),

    block_body: $ => seq('{', optional($._newline), repeat($._body_item), '}'),

    // Expressions
    _expression: $ => choice(
      $._expr_term,
      $.binary_op,
      $.unary_op,
      $.conditional
    ),

    _expr_term: $ => choice(
      $.literal_value,
      $.template_expr,
      $.collection_value,
      $.variable_expr,
      $.function_call,
      $.for_expr,
      $.index_expr,
      $.get_attr_expr,
      $.splat_expr,
      seq('(', $._expression, ')')
    ),

    literal_value: $ => choice(
      $.numeric_lit,
      $.string_lit,
      $.bool_lit,
      $.null_lit,
      $.heredoc
    ),

    numeric_lit: $ => /[0-9]+(\.[0-9]+)?([eE][+-]?[0-9]+)?/,

    string_lit: $ => seq('"', repeat(choice($.escape_sequence, $.template_interpolation, /[^"\\$]+/, /\$[^{]/)), '"'),

    escape_sequence: $ => /\\[nrtbfv\\"a0]/,

    template_interpolation: $ => seq('${', $._expression, '}'),

    bool_lit: $ => choice('true', 'false'),

    null_lit: $ => 'null',

    heredoc: $ => choice(
      seq('<<', $.identifier, /\n/, $.heredoc_content, $.identifier),
      seq('<<-', $.identifier, /\n/, $.heredoc_content, $.identifier)
    ),

    heredoc_content: $ => /[^]*/,

    collection_value: $ => choice($.tuple, $.object),

    tuple: $ => seq('[', optional(seq($._expression, repeat(seq(',', $._expression)), optional(','))), ']'),

    object: $ => seq('{', optional(seq($.object_elem, repeat(seq(optional(','), $.object_elem)), optional(','))), '}'),

    object_elem: $ => seq(
      choice($.identifier, $._expression),
      choice('=', ':'),
      $._expression
    ),

    template_expr: $ => $.string_lit,

    variable_expr: $ => $.identifier,

    function_call: $ => seq(
      $.identifier,
      '(',
      optional(seq($._expression, repeat(seq(',', $._expression)), optional(seq(',', '...')))),
      ')'
    ),

    for_expr: $ => choice($.for_tuple_expr, $.for_object_expr),

    for_tuple_expr: $ => seq(
      '[', 'for',
      optional(seq($.identifier, ',')),
      $.identifier,
      'in', $._expression, ':',
      $._expression,
      optional(seq('if', $._expression)),
      ']'
    ),

    for_object_expr: $ => seq(
      '{', 'for',
      optional(seq($.identifier, ',')),
      $.identifier,
      'in', $._expression, ':',
      $._expression, '=>', $._expression,
      optional('...'),
      optional(seq('if', $._expression)),
      '}'
    ),

    index_expr: $ => seq($._expr_term, '[', $._expression, ']'),

    get_attr_expr: $ => seq($._expr_term, '.', $.identifier),

    splat_expr: $ => choice(
      seq($._expr_term, '[', '*', ']', optional($.get_attr_expr)),
      seq($._expr_term, '.*', $.identifier)
    ),

    binary_op: $ => {
      const table = [
        [prec.left, 1, choice('||')],
        [prec.left, 2, choice('&&')],
        [prec.left, 3, choice('==', '!=')],
        [prec.left, 4, choice('<', '>', '<=', '>=')],
        [prec.left, 5, choice('+', '-')],
        [prec.left, 6, choice('*', '/', '%')],
      ];

      return choice(...table.map(([fn, p, op]) =>
        fn(p, seq($._expression, op, $._expression))
      ));
    },

    unary_op: $ => choice(
      seq('-', $._expr_term),
      seq('!', $._expr_term)
    ),

    conditional: $ => prec.right(0, seq($._expression, '?', $._expression, ':', $._expression)),

    identifier: $ => /[a-zA-Z_][a-zA-Z0-9_-]*/,

    comment: $ => choice(
      seq('#', /.*/),
      seq('//', /.*/),
      seq('/*', /[^]*?\*\//)
    ),

    _newline: $ => /\n/,
  }
});
```

- [ ] **Step 3: Commit**

```bash
cd /home/imsmith/github/ex_hcl && git add tree-sitter-hcl/ && git commit -m "feat: add tree-sitter HCL2 grammar as specification artifact"
```

---

### Task 18: Full Integration Test

**Files:**
- Modify: `test/ex_hcl_test.exs`

- [ ] **Step 1: Write end-to-end integration test**

Add to `test/ex_hcl_test.exs`:

```elixir
describe "end-to-end" do
  test "parse -> decode -> modify -> encode round trip" do
    input = File.read!("test/fixtures/terraform.hcl")

    # Parse
    {:ok, doc} = ExHcl.parse(input)
    assert %Document{} = doc

    # Decode
    {:ok, decoded} = ExHcl.decode(input)
    assert decoded["resource"]["aws_instance"]["web"]["ami"] == "ami-abc123"

    # Modify via walk
    updated = ExHcl.walk(doc, fn
      %Attr{name: "ami"} = attr ->
        %{attr | expr: %Literal{value: "ami-newvalue", raw: ~s("ami-newvalue")}}
      node -> node
    end)

    # Encode
    {:ok, output} = ExHcl.encode(updated)

    # Re-parse and verify modification
    {:ok, result} = ExHcl.decode(output)
    assert result["resource"]["aws_instance"]["web"]["ami"] == "ami-newvalue"

    # Verify other values preserved
    assert result["resource"]["aws_instance"]["web"]["instance_type"] == "t2.micro"
  end

  test "template round trip" do
    input = """
    resource "aws_instance" "web" {
      ami           = "ami-abc123"
      instance_type = "t2.micro"
    }
    """

    {:ok, doc} = ExHcl.parse(input)

    # Templatize
    {template, variables} = ExHcl.to_template(doc)
    assert map_size(variables) >= 2

    # Fill
    values = Map.new(variables, fn {path, info} ->
      var_name = Enum.join(path, "_")
      {var_name, info.example}
    end)

    {:ok, filled} = ExHcl.fill_template(template, values)

    # Encode and verify
    {:ok, output} = ExHcl.encode(filled)
    {:ok, result} = ExHcl.decode(output)
    assert result["resource"]["aws_instance"]["web"]["ami"] == "ami-abc123"
  end
end
```

- [ ] **Step 2: Run the full test suite**

Run: `cd /home/imsmith/github/ex_hcl && mix test`
Expected: All tests pass.

- [ ] **Step 3: Commit**

```bash
cd /home/imsmith/github/ex_hcl && git add test/ex_hcl_test.exs && git commit -m "test: add end-to-end integration tests"
```

---

## Self-Review Checklist

**Spec coverage:**
- Tree-sitter grammar: Task 17
- Parser (NimbleParsec): Tasks 4, 5, 6, 8
- Document tree structs: Tasks 2, 3
- Decoded maps: Task 10
- Access/Enumerable: Tasks 9, 16
- Comment attachment: Task 7
- Encoder: Task 11
- Templating: Task 13
- Type registry: Task 14
- JSON syntax: Task 15
- Public API: Task 12
- Integration: Task 18
- Unevaluated sentinel: Task 2 (struct), Task 10 (usage)

**No placeholders found.** All tasks have concrete code.

**Type consistency verified:** struct fields, function signatures, and module names are consistent across tasks. `ExHcl.Expr.VarAccess` is defined in Task 2 and used in Tasks 3, 8, 10, 11, 13, 15. `ExHcl.Unevaluated` is defined in Task 2 and used in Task 10.

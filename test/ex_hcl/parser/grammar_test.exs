defmodule ExHcl.Parser.GrammarTest do
  @moduledoc """
  Tests for the recursive descent grammar parser.
  """

  use ExUnit.Case, async: true

  alias ExHcl.Parser.Grammar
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

  describe "attributes" do
    test "string attribute" do
      assert {:ok, %Document{body: [attr]}} = Grammar.parse(~s(name = "hello"))
      assert %Attr{name: "name", expr: %Literal{value: "hello", raw: ~s("hello")}} = attr
      assert attr.meta.line == 1
    end

    test "number attribute" do
      assert {:ok, %Document{body: [attr]}} = Grammar.parse("count = 42")
      assert %Attr{name: "count", expr: %Literal{value: 42, raw: "42"}} = attr
    end

    test "boolean attribute" do
      assert {:ok, %Document{body: [attr]}} = Grammar.parse("enabled = true")
      assert %Attr{name: "enabled", expr: %Literal{value: true, raw: "true"}} = attr
    end

    test "null attribute" do
      assert {:ok, %Document{body: [attr]}} = Grammar.parse("value = null")
      assert %Attr{name: "value", expr: %Literal{value: nil, raw: "null"}} = attr
    end

    test "bare identifier as expression" do
      assert {:ok, %Document{body: [attr]}} = Grammar.parse("type = string")
      assert %Attr{name: "type", expr: %VarAccess{name: "string", keys: []}} = attr
    end

    test "object expression" do
      input = ~s(tags = { Name = "hello" })
      assert {:ok, %Document{body: [attr]}} = Grammar.parse(input)
      assert %Attr{name: "tags", expr: %Literal{value: map, raw: "{}"}} = attr
      assert %{"Name" => %Literal{value: "hello"}} = map
    end

    test "list expression" do
      input = ~s(items = ["a", "b"])
      assert {:ok, %Document{body: [attr]}} = Grammar.parse(input)
      assert %Attr{name: "items", expr: %Literal{value: [a, b], raw: "[]"}} = attr
      assert %Literal{value: "a"} = a
      assert %Literal{value: "b"} = b
    end
  end

  describe "blocks" do
    test "empty block" do
      assert {:ok, %Document{body: [block]}} = Grammar.parse("terraform {}")
      assert %Block{type: "terraform", labels: [], body: []} = block
      assert block.meta.line == 1
    end

    test "block with attributes" do
      input = """
      variable "name" {
        default = "world"
      }
      """

      assert {:ok, %Document{body: [block]}} = Grammar.parse(input)
      assert %Block{type: "variable", labels: ["name"], body: [attr]} = block
      assert %Attr{name: "default", expr: %Literal{value: "world"}} = attr
    end

    test "nested blocks" do
      input = """
      resource "aws_instance" "web" {
        provisioner "local-exec" {
          command = "echo hello"
        }
      }
      """

      assert {:ok, %Document{body: [outer]}} = Grammar.parse(input)
      assert %Block{type: "resource", labels: ["aws_instance", "web"], body: [inner]} = outer
      assert %Block{type: "provisioner", labels: ["local-exec"], body: [attr]} = inner
      assert %Attr{name: "command", expr: %Literal{value: "echo hello"}} = attr
    end

    test "block with no labels" do
      input = """
      terraform {
        required_version = "~> 1.0"
      }
      """

      assert {:ok, %Document{body: [block]}} = Grammar.parse(input)
      assert %Block{type: "terraform", labels: [], body: [attr]} = block
      assert %Attr{name: "required_version"} = attr
    end

    test "block with multiple labels" do
      input = """
      resource "aws_instance" "web" {
        ami = "ami-abc123"
      }
      """

      assert {:ok, %Document{body: [block]}} = Grammar.parse(input)
      assert %Block{type: "resource", labels: ["aws_instance", "web"]} = block
    end
  end

  describe "multiple top-level elements" do
    test "multiple blocks" do
      input = """
      variable "a" {
        default = "one"
      }

      variable "b" {
        default = "two"
      }
      """

      assert {:ok, %Document{body: [block_a, block_b]}} = Grammar.parse(input)
      assert %Block{type: "variable", labels: ["a"]} = block_a
      assert %Block{type: "variable", labels: ["b"]} = block_b
    end

    test "mixed blocks and attributes" do
      input = """
      name = "test"

      resource "aws_instance" "web" {
        ami = "ami-123"
      }
      """

      assert {:ok, %Document{body: [attr, block]}} = Grammar.parse(input)
      assert %Attr{name: "name"} = attr
      assert %Block{type: "resource"} = block
    end

    test "fixture file parses successfully" do
      input = File.read!(Path.join([__DIR__, "..", "..", "fixtures", "simple.hcl"]))
      assert {:ok, %Document{body: body}} = Grammar.parse(input)
      assert length(body) == 2

      [variable, resource] = body
      assert %Block{type: "variable", labels: ["name"]} = variable
      assert %Block{type: "resource", labels: ["aws_instance", "web"]} = resource

      # Verify resource body
      assert length(resource.body) == 4
      attr_names = Enum.map(resource.body, fn
        %Attr{name: n} -> n
        %Block{} -> :block
      end)
      assert attr_names == ["ami", "instance_type", "count", "tags"]
    end
  end

  describe "expressions" do
    test "binary addition" do
      assert {:ok, %Document{body: [attr]}} = Grammar.parse("x = 1 + 2")
      assert %Attr{expr: %BinaryOp{op: :add, left: %Literal{value: 1}, right: %Literal{value: 2}}} = attr
    end

    test "variable dot access" do
      assert {:ok, %Document{body: [attr]}} = Grammar.parse("x = var.region")
      assert %Attr{expr: %GetAttr{expr: %VarAccess{name: "var"}, key: "region"}} = attr
    end

    test "function call" do
      assert {:ok, %Document{body: [attr]}} = Grammar.parse("x = upper(var.name)")
      assert %Attr{expr: %FuncCall{name: "upper", args: [%GetAttr{expr: %VarAccess{name: "var"}, key: "name"}]}} = attr
    end

    test "conditional ternary" do
      assert {:ok, %Document{body: [attr]}} = Grammar.parse(~s(x = true ? "large" : "small"))

      assert %Attr{
               expr: %Conditional{
                 condition: %Literal{value: true},
                 true_expr: %Literal{value: "large"},
                 false_expr: %Literal{value: "small"}
               }
             } = attr
    end

    test "for tuple expression" do
      assert {:ok, %Document{body: [attr]}} = Grammar.parse("x = [for s in var.subnets : s.cidr]")
      assert %Attr{expr: %ForExpr{val_var: "s", is_object: false}} = attr
    end

    test "for object expression" do
      assert {:ok, %Document{body: [attr]}} = Grammar.parse("x = {for k, v in var.map : k => upper(v)}")
      assert %Attr{expr: %ForExpr{key_var: "k", val_var: "v", is_object: true}} = attr
    end

    test "index access" do
      assert {:ok, %Document{body: [attr]}} = Grammar.parse("x = var.list[0]")
      assert %Attr{expr: %Index{expr: %GetAttr{expr: %VarAccess{name: "var"}, key: "list"}, index: %Literal{value: 0}}} = attr
    end

    test "unary negate" do
      assert {:ok, %Document{body: [attr]}} = Grammar.parse("x = -5")
      assert %Attr{expr: %UnaryOp{op: :negate, operand: %Literal{value: 5}}} = attr
    end

    test "unary not" do
      assert {:ok, %Document{body: [attr]}} = Grammar.parse("x = !true")
      assert %Attr{expr: %UnaryOp{op: :not, operand: %Literal{value: true}}} = attr
    end

    test "template string interpolation" do
      assert {:ok, %Document{body: [attr]}} = Grammar.parse(~s(x = "Hello, ${var.name}!"))
      assert %Attr{expr: %TemplateExpr{parts: ["Hello, ", %GetAttr{expr: %VarAccess{name: "var"}, key: "name"}, "!"]}} = attr
    end

    test "operator precedence: multiplication before addition" do
      assert {:ok, %Document{body: [attr]}} = Grammar.parse("x = 1 + 2 * 3")

      assert %Attr{
               expr: %BinaryOp{
                 op: :add,
                 left: %Literal{value: 1},
                 right: %BinaryOp{op: :multiply, left: %Literal{value: 2}, right: %Literal{value: 3}}
               }
             } = attr
    end

    test "splat expression" do
      assert {:ok, %Document{body: [attr]}} = Grammar.parse("x = aws_instance.web[*].id")

      assert %Attr{
               expr: %Splat{
                 expr: %GetAttr{expr: %VarAccess{name: "aws_instance"}, key: "web"},
                 type: :attr,
                 each: "id"
               }
             } = attr
    end

    test "expressions fixture file parses successfully" do
      input = File.read!(Path.join([__DIR__, "..", "..", "fixtures", "expressions.hcl"]))
      assert {:ok, %Document{body: [block]}} = Grammar.parse(input)
      assert %Block{type: "resource"} = block
      assert length(block.body) == 14
    end
  end
end

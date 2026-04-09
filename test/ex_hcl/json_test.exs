defmodule ExHcl.JsonTest do
  @moduledoc false
  use ExUnit.Case, async: true

  alias ExHcl.{Attr, Block, Document, Literal}
  alias ExHcl.Expr.{GetAttr, TemplateExpr, VarAccess}

  describe "parse/1" do
    test "parses JSON fixture into document tree" do
      json = File.read!("test/fixtures/simple.hcl.json")
      assert {:ok, %Document{body: body}} = ExHcl.Json.parse(json)
      assert [%Block{type: "resource"}] = body
    end

    test "nested objects become blocks with labels" do
      json = ~s({"resource": {"aws_instance": {"web": {"ami": "abc"}}}})
      assert {:ok, %Document{body: [block]}} = ExHcl.Json.parse(json)
      assert %Block{type: "resource", labels: ["aws_instance", "web"]} = block
      assert [%Attr{name: "ami", expr: %Literal{value: "abc"}}] = block.body
    end

    test "strings with interpolation become TemplateExpr" do
      json = ~s({"greeting": "Hello, ${var.name}!"})
      assert {:ok, %Document{body: [attr]}} = ExHcl.Json.parse(json)
      assert %Attr{name: "greeting", expr: %TemplateExpr{parts: parts}} = attr
      assert ["Hello, ", %GetAttr{expr: %VarAccess{name: "var"}, key: "name"}, "!"] = parts
    end

    test "plain strings stay as Literal" do
      json = ~s({"name": "hello"})
      assert {:ok, %Document{body: [attr]}} = ExHcl.Json.parse(json)
      assert %Attr{name: "name", expr: %Literal{value: "hello"}} = attr
    end

    test "numbers are literals" do
      json = ~s({"count": 42, "rate": 3.14})
      assert {:ok, %Document{body: body}} = ExHcl.Json.parse(json)
      values = Enum.map(body, fn %Attr{expr: %Literal{value: v}} -> v end) |> Enum.sort()
      assert values == [3.14, 42]
    end

    test "booleans are literals" do
      json = ~s({"enabled": true, "disabled": false})
      assert {:ok, %Document{body: body}} = ExHcl.Json.parse(json)

      values =
        body
        |> Enum.map(fn %Attr{name: n, expr: %Literal{value: v}} -> {n, v} end)
        |> Map.new()

      assert values == %{"enabled" => true, "disabled" => false}
    end

    test "null becomes nil literal" do
      json = ~s({"nothing": null})
      assert {:ok, %Document{body: [attr]}} = ExHcl.Json.parse(json)
      assert %Attr{name: "nothing", expr: %Literal{value: nil, raw: "null"}} = attr
    end

    test "arrays become literal lists" do
      json = ~s({"tags": ["a", "b"]})
      assert {:ok, %Document{body: [attr]}} = ExHcl.Json.parse(json)
      assert %Attr{name: "tags", expr: %Literal{value: items}} = attr
      assert [%Literal{value: "a"}, %Literal{value: "b"}] = items
    end

    test "returns error for invalid JSON" do
      assert {:error, {:json_decode_error, _}} = ExHcl.Json.parse("{bad")
    end

    test "returns error for non-object root" do
      assert {:error, :root_must_be_object} = ExHcl.Json.parse("[1,2,3]")
    end
  end

  describe "auto-detection" do
    test "JSON input auto-detected by ExHcl.parse/1" do
      json = ~s({"name": "test"})
      assert {:ok, %Document{body: [%Attr{name: "name"}]}} = ExHcl.parse(json)
    end

    test "native HCL auto-detected by ExHcl.parse/1" do
      hcl = ~s(name = "test")
      assert {:ok, %Document{body: [%Attr{name: "name"}]}} = ExHcl.parse(hcl)
    end

    test "explicit format: :json" do
      json = ~s({"count": 1})
      assert {:ok, %Document{}} = ExHcl.parse(json, format: :json)
    end

    test "explicit format: :hcl" do
      hcl = ~s(count = 1)
      assert {:ok, %Document{}} = ExHcl.parse(hcl, format: :hcl)
    end
  end
end

defmodule ExHcl.TemplateTest do
  @moduledoc false
  use ExUnit.Case, async: true

  alias ExHcl.{Attr, Block, Document, Literal}
  alias ExHcl.Expr.{BinaryOp, TemplateExpr, VarAccess}
  alias ExHcl.Template

  # ---------------------------------------------------------------------------
  # 1. to_template replaces literal values and returns correct variable map
  # ---------------------------------------------------------------------------

  describe "to_template/1" do
    test "replaces top-level literal attrs with template vars" do
      doc = %Document{
        body: [
          %Attr{name: "region", expr: %Literal{value: "us-east-1"}},
          %Attr{name: "count", expr: %Literal{value: 3}}
        ]
      }

      {tmpl, vars} = Template.to_template(doc)

      assert %Document{body: [region_attr, count_attr]} = tmpl

      assert region_attr.expr == %TemplateExpr{
               parts: [%VarAccess{name: "var", keys: ["region"]}]
             }

      assert count_attr.expr == %TemplateExpr{
               parts: [%VarAccess{name: "var", keys: ["count"]}]
             }

      assert vars == %{
               ["region"] => %{type: :string, example: "us-east-1"},
               ["count"] => %{type: :number, example: 3}
             }
    end

    test "annotates attr meta with expected_type" do
      doc = %Document{
        body: [%Attr{name: "enabled", expr: %Literal{value: true}}]
      }

      {tmpl, _vars} = Template.to_template(doc)
      [attr] = tmpl.body
      assert attr.meta[:expected_type] == :bool
    end

    test "builds path-based var names for nested block attrs" do
      doc = %Document{
        body: [
          %Block{
            type: "resource",
            labels: ["aws_instance", "web"],
            body: [
              %Attr{name: "ami", expr: %Literal{value: "ami-12345"}},
              %Attr{name: "instance_type", expr: %Literal{value: "t3.micro"}}
            ]
          }
        ]
      }

      {_tmpl, vars} = Template.to_template(doc)

      assert Map.has_key?(vars, ["resource", "aws_instance", "web", "ami"])
      assert Map.has_key?(vars, ["resource", "aws_instance", "web", "instance_type"])
      assert vars[["resource", "aws_instance", "web", "ami"]] == %{type: :string, example: "ami-12345"}
    end

    test "preserves non-literal expressions unchanged" do
      var_expr = %VarAccess{name: "var", keys: ["image_id"]}
      bin_op = %BinaryOp{op: :+, left: %Literal{value: 1}, right: %Literal{value: 2}}

      doc = %Document{
        body: [
          %Attr{name: "ami", expr: var_expr},
          %Attr{name: "sum", expr: bin_op}
        ]
      }

      {tmpl, vars} = Template.to_template(doc)

      [ami_attr, sum_attr] = tmpl.body
      assert ami_attr.expr == var_expr
      assert sum_attr.expr == bin_op
      assert vars == %{}
    end

    test "handles mixed literal and non-literal attrs" do
      var_expr = %VarAccess{name: "var", keys: ["something"]}

      doc = %Document{
        body: [
          %Attr{name: "name", expr: %Literal{value: "foo"}},
          %Attr{name: "ref", expr: var_expr}
        ]
      }

      {tmpl, vars} = Template.to_template(doc)
      [name_attr, ref_attr] = tmpl.body

      assert %TemplateExpr{} = name_attr.expr
      assert ref_attr.expr == var_expr
      assert map_size(vars) == 1
      assert Map.has_key?(vars, ["name"])
    end

    test "handles all literal types" do
      doc = %Document{
        body: [
          %Attr{name: "s", expr: %Literal{value: "hello"}},
          %Attr{name: "i", expr: %Literal{value: 42}},
          %Attr{name: "f", expr: %Literal{value: 3.14}},
          %Attr{name: "b", expr: %Literal{value: true}},
          %Attr{name: "lst", expr: %Literal{value: [1, 2]}},
          %Attr{name: "m", expr: %Literal{value: %{"k" => "v"}}}
        ]
      }

      {_tmpl, vars} = Template.to_template(doc)

      assert vars[["s"]].type == :string
      assert vars[["i"]].type == :number
      assert vars[["f"]].type == :number
      assert vars[["b"]].type == :bool
      assert vars[["lst"]].type == :list
      assert vars[["m"]].type == :map
    end
  end

  # ---------------------------------------------------------------------------
  # 2. fill_template populates values correctly
  # ---------------------------------------------------------------------------

  describe "fill_template/2" do
    test "fills template vars with correct values" do
      doc = %Document{
        body: [
          %Attr{
            name: "region",
            expr: %TemplateExpr{parts: [%VarAccess{name: "var", keys: ["region"]}]},
            meta: %{expected_type: :string}
          }
        ]
      }

      assert {:ok, filled} = Template.fill_template(doc, %{"region" => "eu-west-1"})
      [attr] = filled.body
      assert %Literal{value: "eu-west-1"} = attr.expr
    end

    test "fills nested block attrs" do
      doc = %Document{
        body: [
          %Block{
            type: "resource",
            labels: ["aws_instance", "web"],
            body: [
              %Attr{
                name: "ami",
                expr: %TemplateExpr{
                  parts: [%VarAccess{name: "var", keys: ["resource_aws_instance_web_ami"]}]
                },
                meta: %{expected_type: :string}
              }
            ]
          }
        ]
      }

      assert {:ok, filled} =
               Template.fill_template(doc, %{"resource_aws_instance_web_ami" => "ami-99999"})

      [block] = filled.body
      [attr] = block.body
      assert %Literal{value: "ami-99999"} = attr.expr
    end

    test "returns error on type mismatch — string where number expected" do
      doc = %Document{
        body: [
          %Attr{
            name: "count",
            expr: %TemplateExpr{parts: [%VarAccess{name: "var", keys: ["count"]}]},
            meta: %{expected_type: :number}
          }
        ]
      }

      assert {:error, {:type_mismatch, "count", :number, :string}} =
               Template.fill_template(doc, %{"count" => "not_a_number"})
    end

    test "returns error on type mismatch — number where bool expected" do
      doc = %Document{
        body: [
          %Attr{
            name: "enabled",
            expr: %TemplateExpr{parts: [%VarAccess{name: "var", keys: ["enabled"]}]},
            meta: %{expected_type: :bool}
          }
        ]
      }

      assert {:error, {:type_mismatch, "enabled", :bool, :number}} =
               Template.fill_template(doc, %{"enabled" => 1})
    end

    test "leaves unfilled vars unchanged" do
      tmpl_expr = %TemplateExpr{parts: [%VarAccess{name: "var", keys: ["region"]}]}

      doc = %Document{
        body: [
          %Attr{name: "region", expr: tmpl_expr, meta: %{expected_type: :string}}
        ]
      }

      assert {:ok, filled} = Template.fill_template(doc, %{})
      [attr] = filled.body
      assert attr.expr == tmpl_expr
    end

    test "accepts :any expected_type with any value" do
      doc = %Document{
        body: [
          %Attr{
            name: "val",
            expr: %TemplateExpr{parts: [%VarAccess{name: "var", keys: ["val"]}]},
            meta: %{expected_type: :any}
          }
        ]
      }

      assert {:ok, filled} = Template.fill_template(doc, %{"val" => 42})
      [attr] = filled.body
      assert %Literal{value: 42} = attr.expr
    end

    test "does not alter non-template attrs" do
      var_expr = %VarAccess{name: "var", keys: ["something"]}

      doc = %Document{
        body: [%Attr{name: "ref", expr: var_expr, meta: %{}}]
      }

      assert {:ok, filled} = Template.fill_template(doc, %{"ref" => "ignored"})
      [attr] = filled.body
      assert attr.expr == var_expr
    end
  end

  # ---------------------------------------------------------------------------
  # 3. Round-trip: parse → to_template → fill → encode → verify
  # ---------------------------------------------------------------------------

  describe "round-trip" do
    test "parse → to_template → fill → encode produces expected HCL" do
      hcl = """
      region = "us-east-1"
      count  = 3
      """

      assert {:ok, doc} = ExHcl.parse(hcl)
      {tmpl, vars} = ExHcl.to_template(doc)

      fill_values =
        vars
        |> Enum.map(fn {path, %{example: v}} -> {Enum.join(path, "_"), v} end)
        |> Map.new()

      assert {:ok, filled} = ExHcl.fill_template(tmpl, fill_values)
      assert {:ok, encoded} = ExHcl.encode(filled)

      assert encoded =~ ~s(region = "us-east-1")
      assert encoded =~ "count = 3"
    end
  end
end

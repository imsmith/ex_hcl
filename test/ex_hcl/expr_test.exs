defmodule ExHcl.ExprTest do
  @moduledoc false

  use ExUnit.Case, async: true

  alias ExHcl.Literal
  alias ExHcl.Expr.{BinaryOp, UnaryOp, FuncCall, Conditional, ForExpr, TemplateExpr, Index, GetAttr, Splat}

  describe "ExHcl.Expr.BinaryOp" do
    test "has expected defaults" do
      op = %BinaryOp{}
      assert op.op == nil
      assert op.left == nil
      assert op.right == nil
    end

    test "stores op, left, right" do
      left = %Literal{value: 1, raw: "1"}
      right = %Literal{value: 2, raw: "2"}
      op = %BinaryOp{op: :+, left: left, right: right}
      assert op.op == :+
      assert %Literal{value: 1} = op.left
      assert %Literal{value: 2} = op.right
    end

    test "stores comparison operator with expr nodes" do
      left = %Literal{value: 10, raw: "10"}
      right = %Literal{value: 20, raw: "20"}
      op = %BinaryOp{op: :==, left: left, right: right}
      assert op.op == :==
    end
  end

  describe "ExHcl.Expr.UnaryOp" do
    test "has expected defaults" do
      op = %UnaryOp{}
      assert op.op == nil
      assert op.operand == nil
    end

    test "stores op and operand" do
      operand = %Literal{value: 5, raw: "5"}
      op = %UnaryOp{op: :-, operand: operand}
      assert op.op == :-
      assert %Literal{value: 5} = op.operand
    end

    test "stores logical negation" do
      operand = %Literal{value: true, raw: "true"}
      op = %UnaryOp{op: :!, operand: operand}
      assert op.op == :!
    end
  end

  describe "ExHcl.Expr.FuncCall" do
    test "has expected defaults" do
      call = %FuncCall{}
      assert call.name == ""
      assert call.args == []
      assert call.expand_final == false
    end

    test "stores name and args list" do
      arg1 = %Literal{value: "us-east-1", raw: ~s("us-east-1")}
      arg2 = %Literal{value: 2, raw: "2"}
      call = %FuncCall{name: "cidrsubnet", args: [arg1, arg2]}
      assert call.name == "cidrsubnet"
      assert length(call.args) == 2
      assert %Literal{value: "us-east-1"} = hd(call.args)
    end

    test "stores expand_final flag" do
      arg = %Literal{value: "x", raw: ~s("x")}
      call = %FuncCall{name: "concat", args: [arg], expand_final: true}
      assert call.expand_final == true
    end
  end

  describe "ExHcl.Expr.Conditional" do
    test "has expected defaults" do
      cond_expr = %Conditional{}
      assert cond_expr.condition == nil
      assert cond_expr.true_expr == nil
      assert cond_expr.false_expr == nil
    end

    test "stores condition, true_expr, false_expr" do
      condition = %Literal{value: true, raw: "true"}
      true_expr = %Literal{value: "yes", raw: ~s("yes")}
      false_expr = %Literal{value: "no", raw: ~s("no")}
      cond_expr = %Conditional{condition: condition, true_expr: true_expr, false_expr: false_expr}
      assert %Literal{value: true} = cond_expr.condition
      assert %Literal{value: "yes"} = cond_expr.true_expr
      assert %Literal{value: "no"} = cond_expr.false_expr
    end
  end

  describe "ExHcl.Expr.ForExpr" do
    test "has expected defaults" do
      for_expr = %ForExpr{}
      assert for_expr.key_var == nil
      assert for_expr.val_var == ""
      assert for_expr.collection == nil
      assert for_expr.value_expr == nil
      assert for_expr.key_expr == nil
      assert for_expr.condition == nil
      assert for_expr.is_object == false
    end

    test "stores tuple for-expr components" do
      collection = %Literal{value: [1, 2, 3], raw: "[1, 2, 3]"}
      value_expr = %Literal{value: 1, raw: "v"}
      for_expr = %ForExpr{val_var: "v", collection: collection, value_expr: value_expr}
      assert for_expr.val_var == "v"
      assert %Literal{value: [1, 2, 3]} = for_expr.collection
      assert %Literal{value: 1} = for_expr.value_expr
      assert for_expr.is_object == false
    end

    test "stores object for-expr with key_var, key_expr, condition, and is_object" do
      collection = %Literal{value: %{}, raw: "{}"}
      key_expr = %Literal{value: "k", raw: "k"}
      value_expr = %Literal{value: "v", raw: "v"}
      condition = %Literal{value: true, raw: "true"}
      for_expr = %ForExpr{
        key_var: "k",
        val_var: "v",
        collection: collection,
        key_expr: key_expr,
        value_expr: value_expr,
        condition: condition,
        is_object: true
      }
      assert for_expr.key_var == "k"
      assert for_expr.is_object == true
      assert %Literal{value: true} = for_expr.condition
    end
  end

  describe "ExHcl.Expr.TemplateExpr" do
    test "has expected defaults" do
      tmpl = %TemplateExpr{}
      assert tmpl.parts == []
    end

    test "stores parts as mix of strings and expr nodes" do
      var_node = %ExHcl.Expr.VarAccess{name: "var", keys: ["region"]}
      tmpl = %TemplateExpr{parts: ["arn:aws:s3:::", var_node, "-bucket"]}
      assert length(tmpl.parts) == 3
      assert hd(tmpl.parts) == "arn:aws:s3:::"
      assert %ExHcl.Expr.VarAccess{name: "var"} = Enum.at(tmpl.parts, 1)
      assert List.last(tmpl.parts) == "-bucket"
    end

    test "stores parts with only literal strings" do
      tmpl = %TemplateExpr{parts: ["hello, ", "world"]}
      assert tmpl.parts == ["hello, ", "world"]
    end
  end

  describe "ExHcl.Expr.Index" do
    test "has expected defaults" do
      idx = %Index{}
      assert idx.expr == nil
      assert idx.index == nil
    end

    test "stores expr and index" do
      expr = %ExHcl.Expr.VarAccess{name: "var", keys: ["list"]}
      index = %Literal{value: 0, raw: "0"}
      idx = %Index{expr: expr, index: index}
      assert %ExHcl.Expr.VarAccess{name: "var"} = idx.expr
      assert %Literal{value: 0} = idx.index
    end
  end

  describe "ExHcl.Expr.GetAttr" do
    test "has expected defaults" do
      ga = %GetAttr{}
      assert ga.expr == nil
      assert ga.key == ""
    end

    test "stores expr and key" do
      expr = %ExHcl.Expr.VarAccess{name: "aws_instance", keys: ["web"]}
      ga = %GetAttr{expr: expr, key: "id"}
      assert %ExHcl.Expr.VarAccess{name: "aws_instance"} = ga.expr
      assert ga.key == "id"
    end
  end

  describe "ExHcl.Expr.Splat" do
    test "has expected defaults" do
      splat = %Splat{}
      assert splat.expr == nil
      assert splat.type == :attr
      assert splat.each == nil
    end

    test "stores expr, type :attr, and each traversal" do
      expr = %ExHcl.Expr.VarAccess{name: "aws_instance", keys: []}
      each = %GetAttr{expr: nil, key: "id"}
      splat = %Splat{expr: expr, type: :attr, each: each}
      assert %ExHcl.Expr.VarAccess{name: "aws_instance"} = splat.expr
      assert splat.type == :attr
      assert %GetAttr{key: "id"} = splat.each
    end

    test "stores expr, type :full, and each traversal" do
      expr = %ExHcl.Expr.VarAccess{name: "module", keys: []}
      each = %GetAttr{expr: nil, key: "subnet_id"}
      splat = %Splat{expr: expr, type: :full, each: each}
      assert splat.type == :full
    end
  end
end

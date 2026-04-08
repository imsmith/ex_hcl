defmodule ExHcl.DecoderTest do
  @moduledoc false
  use ExUnit.Case, async: true

  alias ExHcl.{Attr, Block, Comment, Document, Literal, Unevaluated}
  alias ExHcl.Decoder

  alias ExHcl.Expr.{
    BinaryOp,
    Conditional,
    ForExpr,
    FuncCall,
    GetAttr,
    TemplateExpr,
    VarAccess
  }

  # --- 1. Simple attributes → map ---

  describe "simple attributes" do
    test "decodes literal attributes to plain map" do
      doc = %Document{
        body: [
          %Attr{name: "name", expr: %Literal{value: "hello"}},
          %Attr{name: "count", expr: %Literal{value: 42}},
          %Attr{name: "enabled", expr: %Literal{value: true}}
        ]
      }

      assert {:ok, %{"name" => "hello", "count" => 42, "enabled" => true}} =
               Decoder.decode(doc)
    end
  end

  # --- 2. Blocks with Terraform-style nesting ---

  describe "blocks with labels" do
    test "labels become nested map keys" do
      doc = %Document{
        body: [
          %Block{
            type: "resource",
            labels: ["aws_instance", "web"],
            body: [
              %Attr{name: "ami", expr: %Literal{value: "ami-abc123"}},
              %Attr{name: "instance_type", expr: %Literal{value: "t2.micro"}}
            ]
          }
        ]
      }

      assert {:ok, result} = Decoder.decode(doc)

      assert result == %{
               "resource" => %{
                 "aws_instance" => %{
                   "web" => %{
                     "ami" => "ami-abc123",
                     "instance_type" => "t2.micro"
                   }
                 }
               }
             }
    end
  end

  # --- 3. Block with no labels ---

  describe "block with no labels" do
    test "type key wraps body directly" do
      doc = %Document{
        body: [
          %Block{
            type: "locals",
            labels: [],
            body: [
              %Attr{name: "name", expr: %Literal{value: "foo"}}
            ]
          }
        ]
      }

      assert {:ok, %{"locals" => %{"name" => "foo"}}} = Decoder.decode(doc)
    end
  end

  # --- 4. Multiple blocks of same type merge ---

  describe "block merging" do
    test "multiple blocks of same type deep merge" do
      doc = %Document{
        body: [
          %Block{
            type: "resource",
            labels: ["aws_instance", "web"],
            body: [%Attr{name: "ami", expr: %Literal{value: "ami-abc123"}}]
          },
          %Block{
            type: "resource",
            labels: ["aws_instance", "api"],
            body: [%Attr{name: "ami", expr: %Literal{value: "ami-xyz789"}}]
          }
        ]
      }

      assert {:ok, result} = Decoder.decode(doc)

      assert result == %{
               "resource" => %{
                 "aws_instance" => %{
                   "web" => %{"ami" => "ami-abc123"},
                   "api" => %{"ami" => "ami-xyz789"}
                 }
               }
             }
    end
  end

  # --- 5. Unevaluated expressions ---

  describe "unevaluated expressions" do
    test "var access without binding produces Unevaluated" do
      doc = %Document{
        body: [
          %Attr{
            name: "region",
            expr: %VarAccess{name: "var", keys: ["region"]}
          }
        ]
      }

      assert {:ok, %{"region" => %Unevaluated{source: "var.region"}}} = Decoder.decode(doc)
    end
  end

  # --- 6. Evaluating with vars ---

  describe "evaluating with vars" do
    test "resolves var access with provided bindings" do
      doc = %Document{
        body: [
          %Attr{
            name: "region",
            expr: %VarAccess{name: "var", keys: ["region"]}
          }
        ]
      }

      assert {:ok, %{"region" => "us-west-2"}} =
               Decoder.decode(doc, vars: %{"var" => %{"region" => "us-west-2"}})
    end
  end

  # --- 7. Evaluating with functions ---

  describe "evaluating with functions" do
    test "calls provided function on resolved args" do
      doc = %Document{
        body: [
          %Attr{
            name: "upper_name",
            expr: %FuncCall{name: "upper", args: [%Literal{value: "hello"}]}
          }
        ]
      }

      assert {:ok, %{"upper_name" => "HELLO"}} =
               Decoder.decode(doc, functions: %{"upper" => &String.upcase/1})
    end

    test "function with unresolved arg produces Unevaluated" do
      doc = %Document{
        body: [
          %Attr{
            name: "result",
            expr: %FuncCall{name: "upper", args: [%VarAccess{name: "x", keys: []}]}
          }
        ]
      }

      assert {:ok, %{"result" => %Unevaluated{}}} =
               Decoder.decode(doc, functions: %{"upper" => &String.upcase/1})
    end

    test "unknown function produces Unevaluated" do
      doc = %Document{
        body: [
          %Attr{
            name: "result",
            expr: %FuncCall{name: "unknown", args: [%Literal{value: "hello"}]}
          }
        ]
      }

      assert {:ok, %{"result" => %Unevaluated{source: "unknown()"}}} = Decoder.decode(doc)
    end
  end

  # --- 8. Binary operations between literals ---

  describe "binary operations" do
    test "evaluates arithmetic between literals" do
      doc = %Document{
        body: [
          %Attr{
            name: "sum",
            expr: %BinaryOp{
              op: :+,
              left: %Literal{value: 1},
              right: %Literal{value: 2}
            }
          }
        ]
      }

      assert {:ok, %{"sum" => 3}} = Decoder.decode(doc)
    end

    test "unevaluated operand produces Unevaluated" do
      doc = %Document{
        body: [
          %Attr{
            name: "result",
            expr: %BinaryOp{
              op: :+,
              left: %VarAccess{name: "x", keys: []},
              right: %Literal{value: 1}
            }
          }
        ]
      }

      assert {:ok, %{"result" => %Unevaluated{}}} = Decoder.decode(doc)
    end

    test "boolean operators" do
      doc = %Document{
        body: [
          %Attr{
            name: "result",
            expr: %BinaryOp{
              op: :==,
              left: %Literal{value: 1},
              right: %Literal{value: 1}
            }
          }
        ]
      }

      assert {:ok, %{"result" => true}} = Decoder.decode(doc)
    end
  end

  # --- 9. Template string evaluation ---

  describe "template expressions" do
    test "evaluates template with all resolved parts" do
      doc = %Document{
        body: [
          %Attr{
            name: "greeting",
            expr: %TemplateExpr{
              parts: [
                "Hello, ",
                %VarAccess{name: "name", keys: []},
                "!"
              ]
            }
          }
        ]
      }

      assert {:ok, %{"greeting" => "Hello, world!"}} =
               Decoder.decode(doc, vars: %{"name" => "world"})
    end

    test "unresolved interpolation produces Unevaluated" do
      doc = %Document{
        body: [
          %Attr{
            name: "greeting",
            expr: %TemplateExpr{
              parts: ["Hello, ", %VarAccess{name: "name", keys: []}]
            }
          }
        ]
      }

      assert {:ok, %{"greeting" => %Unevaluated{source: "template"}}} = Decoder.decode(doc)
    end
  end

  # --- 10. Conditional evaluation ---

  describe "conditional expressions" do
    test "evaluates true branch" do
      doc = %Document{
        body: [
          %Attr{
            name: "result",
            expr: %Conditional{
              condition: %Literal{value: true},
              true_expr: %Literal{value: "yes"},
              false_expr: %Literal{value: "no"}
            }
          }
        ]
      }

      assert {:ok, %{"result" => "yes"}} = Decoder.decode(doc)
    end

    test "evaluates false branch" do
      doc = %Document{
        body: [
          %Attr{
            name: "result",
            expr: %Conditional{
              condition: %Literal{value: false},
              true_expr: %Literal{value: "yes"},
              false_expr: %Literal{value: "no"}
            }
          }
        ]
      }

      assert {:ok, %{"result" => "no"}} = Decoder.decode(doc)
    end

    test "unresolvable condition produces Unevaluated" do
      doc = %Document{
        body: [
          %Attr{
            name: "result",
            expr: %Conditional{
              condition: %VarAccess{name: "flag", keys: []},
              true_expr: %Literal{value: "yes"},
              false_expr: %Literal{value: "no"}
            }
          }
        ]
      }

      assert {:ok, %{"result" => %Unevaluated{source: "conditional"}}} = Decoder.decode(doc)
    end
  end

  # --- 11. For expression evaluation ---

  describe "for expressions" do
    test "list for expression" do
      doc = %Document{
        body: [
          %Attr{
            name: "doubled",
            expr: %ForExpr{
              val_var: "x",
              collection: %Literal{value: [1, 2, 3]},
              value_expr: %BinaryOp{
                op: :*,
                left: %VarAccess{name: "x", keys: []},
                right: %Literal{value: 2}
              },
              is_object: false
            }
          }
        ]
      }

      assert {:ok, %{"doubled" => [2, 4, 6]}} = Decoder.decode(doc)
    end

    test "object for expression" do
      doc = %Document{
        body: [
          %Attr{
            name: "mapped",
            expr: %ForExpr{
              val_var: "v",
              key_var: "k",
              collection: %Literal{value: %{"a" => 1, "b" => 2}},
              key_expr: %VarAccess{name: "k", keys: []},
              value_expr: %BinaryOp{
                op: :*,
                left: %VarAccess{name: "v", keys: []},
                right: %Literal{value: 10}
              },
              is_object: true
            }
          }
        ]
      }

      assert {:ok, %{"mapped" => %{"a" => 10, "b" => 20}}} = Decoder.decode(doc)
    end

    test "unresolvable collection produces Unevaluated" do
      doc = %Document{
        body: [
          %Attr{
            name: "result",
            expr: %ForExpr{
              val_var: "x",
              collection: %VarAccess{name: "items", keys: []},
              value_expr: %VarAccess{name: "x", keys: []},
              is_object: false
            }
          }
        ]
      }

      assert {:ok, %{"result" => %Unevaluated{source: "for"}}} = Decoder.decode(doc)
    end

    test "for expression with condition" do
      doc = %Document{
        body: [
          %Attr{
            name: "evens",
            expr: %ForExpr{
              val_var: "x",
              collection: %Literal{value: [1, 2, 3, 4]},
              value_expr: %VarAccess{name: "x", keys: []},
              condition: %BinaryOp{
                op: :==,
                left: %BinaryOp{
                  op: :%,
                  left: %VarAccess{name: "x", keys: []},
                  right: %Literal{value: 2}
                },
                right: %Literal{value: 0}
              },
              is_object: false
            }
          }
        ]
      }

      assert {:ok, %{"evens" => [2, 4]}} = Decoder.decode(doc)
    end
  end

  # --- Comments are ignored ---

  describe "comments" do
    test "comments in body are skipped" do
      doc = %Document{
        body: [
          %Comment{text: "# this is a comment", position: :leading},
          %Attr{name: "name", expr: %Literal{value: "hello"}},
          %Comment{text: "# another comment", position: :trailing}
        ]
      }

      assert {:ok, %{"name" => "hello"}} = Decoder.decode(doc)
    end
  end

  # --- GetAttr ---

  describe "get_attr expressions" do
    test "resolves attribute access on a map" do
      doc = %Document{
        body: [
          %Attr{
            name: "region",
            expr: %GetAttr{
              expr: %VarAccess{name: "settings", keys: []},
              key: "region"
            }
          }
        ]
      }

      assert {:ok, %{"region" => "us-east-1"}} =
               Decoder.decode(doc, vars: %{"settings" => %{"region" => "us-east-1"}})
    end

    test "unevaluated base produces Unevaluated" do
      doc = %Document{
        body: [
          %Attr{
            name: "region",
            expr: %GetAttr{
              expr: %VarAccess{name: "settings", keys: []},
              key: "region"
            }
          }
        ]
      }

      assert {:ok, %{"region" => %Unevaluated{source: "settings.region"}}} = Decoder.decode(doc)
    end
  end
end

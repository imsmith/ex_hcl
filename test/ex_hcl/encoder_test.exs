defmodule ExHcl.EncoderTest do
  @moduledoc false
  use ExUnit.Case, async: true

  alias ExHcl.{Attr, Block, Comment, Document, Literal}
  alias ExHcl.Encoder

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

  # --- 1. Simple attribute encoding ---

  describe "simple attribute encoding" do
    test "encodes string attribute" do
      doc = %Document{
        body: [
          %Attr{name: "name", expr: %Literal{value: "hello"}}
        ]
      }

      assert {:ok, result} = Encoder.encode(doc)
      assert result == "name = \"hello\"\n"
    end

    test "encodes integer attribute" do
      doc = %Document{
        body: [
          %Attr{name: "count", expr: %Literal{value: 42}}
        ]
      }

      assert {:ok, result} = Encoder.encode(doc)
      assert result == "count = 42\n"
    end

    test "encodes boolean attribute" do
      doc = %Document{
        body: [
          %Attr{name: "enabled", expr: %Literal{value: true}}
        ]
      }

      assert {:ok, result} = Encoder.encode(doc)
      assert result == "enabled = true\n"
    end

    test "encodes null attribute" do
      doc = %Document{
        body: [
          %Attr{name: "nothing", expr: %Literal{value: nil}}
        ]
      }

      assert {:ok, result} = Encoder.encode(doc)
      assert result == "nothing = null\n"
    end

    test "encodes float attribute" do
      doc = %Document{
        body: [
          %Attr{name: "ratio", expr: %Literal{value: 3.14}}
        ]
      }

      assert {:ok, result} = Encoder.encode(doc)
      assert String.starts_with?(result, "ratio = 3.14")
    end

    test "uses raw when available" do
      doc = %Document{
        body: [
          %Attr{name: "version", expr: %Literal{value: "1.0", raw: "\"1.0\""}}
        ]
      }

      assert {:ok, result} = Encoder.encode(doc)
      assert result == "version = \"1.0\"\n"
    end

    test "encodes multiple attributes" do
      doc = %Document{
        body: [
          %Attr{name: "name", expr: %Literal{value: "hello"}},
          %Attr{name: "count", expr: %Literal{value: 42}}
        ]
      }

      assert {:ok, result} = Encoder.encode(doc)
      assert result == "name = \"hello\"\ncount = 42\n"
    end

    test "escapes special characters in strings" do
      doc = %Document{
        body: [
          %Attr{name: "msg", expr: %Literal{value: "line1\nline2\t\"quoted\"\\"}}
        ]
      }

      assert {:ok, result} = Encoder.encode(doc)
      assert result == "msg = \"line1\\nline2\\t\\\"quoted\\\"\\\\\"\n"
    end
  end

  # --- 2. Block with attributes (check indentation) ---

  describe "block with attributes" do
    test "encodes block with indented attributes" do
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

      assert {:ok, result} = Encoder.encode(doc)

      expected = """
      resource "aws_instance" "web" {
        ami = "ami-abc123"
        instance_type = "t2.micro"
      }
      """

      assert result == expected
    end

    test "encodes block with no labels" do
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

      assert {:ok, result} = Encoder.encode(doc)

      expected = """
      locals {
        name = "foo"
      }
      """

      assert result == expected
    end

    test "blank line before blocks except first" do
      doc = %Document{
        body: [
          %Attr{name: "version", expr: %Literal{value: "1.0"}},
          %Block{
            type: "resource",
            labels: ["aws_instance", "web"],
            body: [
              %Attr{name: "ami", expr: %Literal{value: "ami-123"}}
            ]
          }
        ]
      }

      assert {:ok, result} = Encoder.encode(doc)
      assert result =~ "version = \"1.0\"\n\nresource"
    end
  end

  # --- 3. Nested blocks (deeper indentation) ---

  describe "nested blocks" do
    test "encodes nested blocks with deeper indentation" do
      doc = %Document{
        body: [
          %Block{
            type: "resource",
            labels: ["aws_instance", "web"],
            body: [
              %Attr{name: "ami", expr: %Literal{value: "ami-abc123"}},
              %Block{
                type: "provisioner",
                labels: ["local-exec"],
                body: [
                  %Attr{name: "command", expr: %Literal{value: "echo hello"}}
                ]
              }
            ]
          }
        ]
      }

      assert {:ok, result} = Encoder.encode(doc)
      assert result =~ "  ami = \"ami-abc123\""
      assert result =~ "  provisioner \"local-exec\" {"
      assert result =~ "    command = \"echo hello\""
      assert result =~ "  }\n"
    end
  end

  # --- 4. Comments (leading, inline, floating) ---

  describe "comments" do
    test "encodes leading comments before attribute" do
      doc = %Document{
        body: [
          %Attr{
            name: "name",
            expr: %Literal{value: "hello"},
            comments: [%Comment{text: "# This is the name", position: :leading}]
          }
        ]
      }

      assert {:ok, result} = Encoder.encode(doc)
      assert result == "# This is the name\nname = \"hello\"\n"
    end

    test "encodes inline comment after attribute" do
      doc = %Document{
        body: [
          %Attr{
            name: "name",
            expr: %Literal{value: "hello"},
            comments: [%Comment{text: "# inline", position: :inline}]
          }
        ]
      }

      assert {:ok, result} = Encoder.encode(doc)
      assert result == "name = \"hello\" # inline\n"
    end

    test "encodes trailing comment after attribute" do
      doc = %Document{
        body: [
          %Attr{
            name: "name",
            expr: %Literal{value: "hello"},
            comments: [%Comment{text: "# trailing", position: :trailing}]
          }
        ]
      }

      assert {:ok, result} = Encoder.encode(doc)
      assert result == "name = \"hello\" # trailing\n"
    end

    test "encodes floating comment in body" do
      doc = %Document{
        body: [
          %Attr{name: "a", expr: %Literal{value: 1}},
          %Comment{text: "# floating comment", position: :floating},
          %Attr{name: "b", expr: %Literal{value: 2}}
        ]
      }

      assert {:ok, result} = Encoder.encode(doc)
      assert result =~ "a = 1\n"
      assert result =~ "# floating comment\n"
      assert result =~ "b = 2\n"
    end

    test "encodes leading comment on block" do
      doc = %Document{
        body: [
          %Block{
            type: "resource",
            labels: ["aws_instance", "web"],
            body: [],
            comments: [%Comment{text: "# A resource", position: :leading}]
          }
        ]
      }

      assert {:ok, result} = Encoder.encode(doc)
      assert result =~ "# A resource\nresource"
    end
  end

  # --- 5. All expression types ---

  describe "expression encoding" do
    test "VarAccess" do
      doc = %Document{
        body: [
          %Attr{name: "x", expr: %VarAccess{name: "var", keys: ["region"]}}
        ]
      }

      assert {:ok, result} = Encoder.encode(doc)
      assert result == "x = var.region\n"
    end

    test "GetAttr" do
      doc = %Document{
        body: [
          %Attr{
            name: "x",
            expr: %GetAttr{
              expr: %VarAccess{name: "aws_instance", keys: ["web"]},
              key: "id"
            }
          }
        ]
      }

      assert {:ok, result} = Encoder.encode(doc)
      assert result == "x = aws_instance.web.id\n"
    end

    test "Index" do
      doc = %Document{
        body: [
          %Attr{
            name: "x",
            expr: %Index{
              expr: %VarAccess{name: "list", keys: []},
              index: %Literal{value: 0}
            }
          }
        ]
      }

      assert {:ok, result} = Encoder.encode(doc)
      assert result == "x = list[0]\n"
    end

    test "BinaryOp with symbol atoms" do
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

      assert {:ok, result} = Encoder.encode(doc)
      assert result == "sum = 1 + 2\n"
    end

    test "BinaryOp with named atoms" do
      doc = %Document{
        body: [
          %Attr{
            name: "result",
            expr: %BinaryOp{
              op: :eq,
              left: %VarAccess{name: "x", keys: []},
              right: %Literal{value: 1}
            }
          }
        ]
      }

      assert {:ok, result} = Encoder.encode(doc)
      assert result == "result = x == 1\n"
    end

    test "UnaryOp negate" do
      doc = %Document{
        body: [
          %Attr{
            name: "x",
            expr: %UnaryOp{op: :-, operand: %Literal{value: 1}}
          }
        ]
      }

      assert {:ok, result} = Encoder.encode(doc)
      assert result == "x = -1\n"
    end

    test "UnaryOp not" do
      doc = %Document{
        body: [
          %Attr{
            name: "x",
            expr: %UnaryOp{op: :!, operand: %VarAccess{name: "enabled", keys: []}}
          }
        ]
      }

      assert {:ok, result} = Encoder.encode(doc)
      assert result == "x = !enabled\n"
    end

    test "UnaryOp named atoms" do
      doc = %Document{
        body: [
          %Attr{
            name: "x",
            expr: %UnaryOp{op: :negate, operand: %Literal{value: 5}}
          }
        ]
      }

      assert {:ok, result} = Encoder.encode(doc)
      assert result == "x = -5\n"
    end

    test "FuncCall" do
      doc = %Document{
        body: [
          %Attr{
            name: "x",
            expr: %FuncCall{
              name: "length",
              args: [%VarAccess{name: "list", keys: []}]
            }
          }
        ]
      }

      assert {:ok, result} = Encoder.encode(doc)
      assert result == "x = length(list)\n"
    end

    test "FuncCall with expand_final" do
      doc = %Document{
        body: [
          %Attr{
            name: "x",
            expr: %FuncCall{
              name: "merge",
              args: [
                %VarAccess{name: "a", keys: []},
                %VarAccess{name: "b", keys: []}
              ],
              expand_final: true
            }
          }
        ]
      }

      assert {:ok, result} = Encoder.encode(doc)
      assert result == "x = merge(a, b...)\n"
    end

    test "Conditional" do
      doc = %Document{
        body: [
          %Attr{
            name: "x",
            expr: %Conditional{
              condition: %VarAccess{name: "enabled", keys: []},
              true_expr: %Literal{value: "yes"},
              false_expr: %Literal{value: "no"}
            }
          }
        ]
      }

      assert {:ok, result} = Encoder.encode(doc)
      assert result == "x = enabled ? \"yes\" : \"no\"\n"
    end

    test "ForExpr list" do
      doc = %Document{
        body: [
          %Attr{
            name: "x",
            expr: %ForExpr{
              val_var: "v",
              collection: %VarAccess{name: "list", keys: []},
              value_expr: %VarAccess{name: "v", keys: []},
              is_object: false
            }
          }
        ]
      }

      assert {:ok, result} = Encoder.encode(doc)
      assert result == "x = [for v in list : v]\n"
    end

    test "ForExpr object with condition" do
      doc = %Document{
        body: [
          %Attr{
            name: "x",
            expr: %ForExpr{
              key_var: "k",
              val_var: "v",
              collection: %VarAccess{name: "map", keys: []},
              key_expr: %VarAccess{name: "k", keys: []},
              value_expr: %VarAccess{name: "v", keys: []},
              condition: %BinaryOp{
                op: :!=,
                left: %VarAccess{name: "v", keys: []},
                right: %Literal{value: nil}
              },
              is_object: true
            }
          }
        ]
      }

      assert {:ok, result} = Encoder.encode(doc)
      assert result == "x = {for k, v in map : k => v if v != null}\n"
    end

    test "TemplateExpr" do
      doc = %Document{
        body: [
          %Attr{
            name: "x",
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

      assert {:ok, result} = Encoder.encode(doc)
      assert result == "x = \"Hello, ${name}!\"\n"
    end

    test "Splat full" do
      doc = %Document{
        body: [
          %Attr{
            name: "ids",
            expr: %Splat{
              expr: %VarAccess{name: "aws_instance", keys: ["web"]},
              type: :full,
              each: %GetAttr{expr: nil, key: "id"}
            }
          }
        ]
      }

      assert {:ok, result} = Encoder.encode(doc)
      assert result == "ids = aws_instance.web[*].id\n"
    end

    test "literal list" do
      doc = %Document{
        body: [
          %Attr{
            name: "tags",
            expr: %Literal{value: ["a", "b", "c"]}
          }
        ]
      }

      assert {:ok, result} = Encoder.encode(doc)
      assert result == "tags = [\"a\", \"b\", \"c\"]\n"
    end

    test "literal map" do
      doc = %Document{
        body: [
          %Attr{
            name: "settings",
            expr: %Literal{value: %{"key" => "value"}}
          }
        ]
      }

      assert {:ok, result} = Encoder.encode(doc)
      assert result =~ "settings = {\n"
      assert result =~ "key = \"value\""
      assert result =~ "\n}\n"
    end

    test "atom literal (bare identifier)" do
      doc = %Document{
        body: [
          %Attr{name: "type", expr: %Literal{value: :string}}
        ]
      }

      assert {:ok, result} = Encoder.encode(doc)
      assert result == "type = string\n"
    end
  end

  # --- 6. to_iodata returns iodata ---

  describe "to_iodata/1" do
    test "returns {:ok, iodata}" do
      doc = %Document{
        body: [
          %Attr{name: "x", expr: %Literal{value: 1}}
        ]
      }

      assert {:ok, iodata} = Encoder.to_iodata(doc)
      assert is_list(iodata)
      assert IO.iodata_to_binary(iodata) == "x = 1\n"
    end
  end

  # --- 7. Round-trip structural equivalence ---

  describe "round-trip" do
    test "encode produces structurally valid HCL for a complex document" do
      doc = %Document{
        body: [
          %Attr{
            name: "version",
            expr: %Literal{value: "1.0"},
            comments: [%Comment{text: "# Version config", position: :leading}]
          },
          %Block{
            type: "resource",
            labels: ["aws_instance", "web"],
            body: [
              %Attr{name: "ami", expr: %Literal{value: "ami-abc123"}},
              %Attr{name: "instance_type", expr: %Literal{value: "t2.micro"}},
              %Attr{
                name: "count",
                expr: %Conditional{
                  condition: %VarAccess{name: "enabled", keys: []},
                  true_expr: %Literal{value: 1},
                  false_expr: %Literal{value: 0}
                }
              },
              %Block{
                type: "tags",
                labels: [],
                body: [
                  %Attr{name: "Name", expr: %Literal{value: "web-server"}}
                ]
              }
            ],
            comments: [%Comment{text: "# Main instance", position: :leading}]
          }
        ]
      }

      assert {:ok, result} = Encoder.encode(doc)

      # Verify structural properties
      assert result =~ "# Version config"
      assert result =~ "version = \"1.0\""
      assert result =~ "# Main instance"
      assert result =~ "resource \"aws_instance\" \"web\" {"
      assert result =~ "  ami = \"ami-abc123\""
      assert result =~ "  instance_type = \"t2.micro\""
      assert result =~ "  count = enabled ? 1 : 0"
      assert result =~ "  tags {"
      assert result =~ "    Name = \"web-server\""
      assert result =~ "  }"
    end
  end

  # --- 8. Empty document ---

  describe "edge cases" do
    test "empty document" do
      doc = %Document{body: []}
      assert {:ok, ""} = Encoder.encode(doc)
    end

    test "empty block" do
      doc = %Document{
        body: [
          %Block{type: "empty", labels: [], body: []}
        ]
      }

      assert {:ok, result} = Encoder.encode(doc)
      assert result =~ "empty {\n}\n"
    end
  end
end

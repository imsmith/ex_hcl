defmodule ExHcl.DataModelTest do
  @moduledoc false

  use ExUnit.Case, async: true

  alias ExHcl.{Attr, Block, Comment, Document, Literal, Unevaluated}
  alias ExHcl.Expr.VarAccess

  describe "ExHcl.Document" do
    test "creates with empty body by default" do
      doc = %Document{}
      assert doc.body == []
    end

    test "creates with a list of blocks" do
      block = %Block{type: "resource", labels: ["aws_instance", "web"]}
      doc = %Document{body: [block]}
      assert [%Block{type: "resource"}] = doc.body
    end

    test "creates with a list of attrs" do
      attr = %Attr{name: "region", expr: "us-east-1"}
      doc = %Document{body: [attr]}
      assert [%Attr{name: "region"}] = doc.body
    end

    test "creates with mixed blocks and attrs" do
      block = %Block{type: "provider", labels: ["aws"]}
      attr = %Attr{name: "version", expr: "~> 4.0"}
      doc = %Document{body: [attr, block]}
      assert length(doc.body) == 2
    end
  end

  describe "ExHcl.Block" do
    test "has all expected fields with defaults" do
      block = %Block{}
      assert block.type == nil
      assert block.labels == []
      assert block.body == []
      assert block.comments == []
      assert block.meta == %{}
    end

    test "accepts type and labels" do
      block = %Block{type: "resource", labels: ["aws_s3_bucket", "main"]}
      assert block.type == "resource"
      assert block.labels == ["aws_s3_bucket", "main"]
    end

    test "accepts nested body" do
      inner_attr = %Attr{name: "bucket", expr: "my-bucket"}
      block = %Block{type: "resource", labels: ["aws_s3_bucket", "main"], body: [inner_attr]}
      assert [%Attr{name: "bucket"}] = block.body
    end

    test "accepts comments" do
      comment = %Comment{text: "# managed by terraform", position: :leading}
      block = %Block{type: "resource", comments: [comment]}
      assert [%Comment{text: "# managed by terraform"}] = block.comments
    end

    test "accepts meta map" do
      block = %Block{meta: %{line: 42, col: 1}}
      assert block.meta == %{line: 42, col: 1}
    end
  end

  describe "ExHcl.Attr" do
    test "has all expected fields with defaults" do
      attr = %Attr{}
      assert attr.name == nil
      assert attr.expr == nil
      assert attr.comments == []
      assert attr.meta == %{}
    end

    test "accepts name and expr" do
      attr = %Attr{name: "ami", expr: "ami-0c55b159cbfafe1f0"}
      assert attr.name == "ami"
      assert attr.expr == "ami-0c55b159cbfafe1f0"
    end
  end

  describe "ExHcl.Comment" do
    test "defaults position to :leading" do
      comment = %Comment{text: "# hello"}
      assert comment.position == :leading
    end

    test "accepts :leading position" do
      comment = %Comment{text: "# before", position: :leading}
      assert comment.position == :leading
    end

    test "accepts :trailing position" do
      comment = %Comment{text: "# after closing brace", position: :trailing}
      assert comment.position == :trailing
    end

    test "accepts :inline position" do
      comment = %Comment{text: "# between attrs", position: :inline}
      assert comment.position == :inline
    end

    test "accepts :floating position" do
      comment = %Comment{text: "# end of file", position: :floating}
      assert comment.position == :floating
    end
  end

  describe "ExHcl.Literal" do
    test "has expected fields with defaults" do
      lit = %Literal{}
      assert lit.value == nil
      assert lit.raw == nil
    end

    test "stores integer value and raw source" do
      lit = %Literal{value: 42, raw: "42"}
      assert lit.value == 42
      assert lit.raw == "42"
    end

    test "stores boolean value and raw source" do
      lit = %Literal{value: true, raw: "true"}
      assert lit.value == true
      assert lit.raw == "true"
    end

    test "stores string value and raw source" do
      lit = %Literal{value: "us-east-1", raw: ~s("us-east-1")}
      assert lit.value == "us-east-1"
      assert lit.raw == ~s("us-east-1")
    end
  end

  describe "ExHcl.Unevaluated" do
    test "has expected fields with defaults" do
      u = %Unevaluated{}
      assert u.source == nil
      assert u.node == nil
    end

    test "stores source and a VarAccess node" do
      var = %VarAccess{name: "var", keys: ["instance_type"]}
      u = %Unevaluated{source: "var.instance_type", node: var}
      assert u.source == "var.instance_type"
      assert %VarAccess{name: "var", keys: ["instance_type"]} = u.node
    end

    test "VarAccess has expected defaults" do
      var = %VarAccess{}
      assert var.name == nil
      assert var.keys == []
    end

    test "VarAccess stores multi-step traversal" do
      var = %VarAccess{name: "module", keys: ["vpc", "id"]}
      assert var.name == "module"
      assert var.keys == ["vpc", "id"]
    end
  end
end

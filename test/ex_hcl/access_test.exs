defmodule ExHcl.AccessTest do
  @moduledoc false
  use ExUnit.Case, async: true

  alias ExHcl.{Document, Block, Attr, Literal}

  # Helper to build a doc with: resource "aws_instance" "web" { ami = "ami-abc123", count = 3 }
  defp sample_doc do
    %Document{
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
    }
  end

  describe "get_in/2" do
    test "through document -> block -> label -> label -> attr" do
      doc = sample_doc()

      assert %Literal{value: "ami-abc123"} =
               get_in(doc, ["resource", "aws_instance", "web", "ami"])
    end

    test "returns nil for missing path" do
      doc = sample_doc()
      assert get_in(doc, ["resource", "aws_instance", "web", "missing"]) == nil
    end

    test "returns nil for wrong label" do
      doc = sample_doc()
      assert get_in(doc, ["resource", "wrong_type", "web", "ami"]) == nil
    end

    test "with block type only" do
      doc = sample_doc()
      result = get_in(doc, ["resource"])
      assert %Block{type: "resource", labels: ["aws_instance", "web"]} = result
    end

    test "with partial labels" do
      doc = sample_doc()
      result = get_in(doc, ["resource", "aws_instance"])
      assert %Block{type: "resource", labels: ["web"]} = result
    end

    test "returns nil for missing block type" do
      doc = sample_doc()
      assert get_in(doc, ["variable"]) == nil
    end

    test "top-level attr access on document" do
      doc = %Document{
        body: [
          %Attr{name: "region", expr: %Literal{value: "us-east-1"}}
        ]
      }

      assert %Literal{value: "us-east-1"} = get_in(doc, ["region"])
    end

    test "block with no labels, body attr access" do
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

      # First get the block, then access its body
      block = get_in(doc, ["locals"])
      assert %Block{type: "locals"} = block
      assert %Literal{value: "foo"} = get_in(block, ["name"])
    end
  end

  describe "put_in/3" do
    test "updates an attribute value" do
      doc = sample_doc()
      new_lit = %Literal{value: "ami-xyz"}
      updated = put_in(doc, ["resource", "aws_instance", "web", "ami"], new_lit)

      assert %Literal{value: "ami-xyz"} =
               get_in(updated, ["resource", "aws_instance", "web", "ami"])

      # Other attrs unchanged
      assert %Literal{value: 3} =
               get_in(updated, ["resource", "aws_instance", "web", "count"])
    end

    test "updates top-level document attr" do
      doc = %Document{
        body: [%Attr{name: "region", expr: %Literal{value: "us-east-1"}}]
      }

      updated = put_in(doc, ["region"], %Literal{value: "us-west-2"})
      assert %Literal{value: "us-west-2"} = get_in(updated, ["region"])
    end
  end

  describe "update_in/3" do
    test "transforms an attribute value" do
      doc = sample_doc()

      updated =
        update_in(doc, ["resource", "aws_instance", "web", "count"], fn lit ->
          %Literal{value: lit.value + 1}
        end)

      assert %Literal{value: 4} =
               get_in(updated, ["resource", "aws_instance", "web", "count"])
    end
  end

  describe "pop_in/2" do
    test "removes an attribute from block body" do
      doc = sample_doc()
      {popped, updated} = pop_in(doc, ["resource", "aws_instance", "web", "ami"])
      assert %Literal{value: "ami-abc123"} = popped
      assert get_in(updated, ["resource", "aws_instance", "web", "ami"]) == nil
    end

    test "pop returns nil for missing key" do
      doc = sample_doc()
      {popped, updated} = pop_in(doc, ["resource", "aws_instance", "web", "missing"])
      assert popped == nil
      assert updated == sample_doc()
    end
  end

  describe "Document.pop/2" do
    test "removes a block from document body" do
      doc = sample_doc()
      {popped, updated} = Document.pop(doc, "resource")
      assert %Block{type: "resource"} = popped
      assert updated.body == []
    end

    test "returns nil for missing key" do
      doc = sample_doc()
      {popped, updated} = Document.pop(doc, "missing")
      assert popped == nil
      assert updated == doc
    end
  end

  describe "Block.pop/2" do
    test "removes attr from block body" do
      block = %Block{
        type: "resource",
        labels: [],
        body: [
          %Attr{name: "ami", expr: %Literal{value: "ami-abc123"}},
          %Attr{name: "count", expr: %Literal{value: 3}}
        ]
      }

      {popped, updated} = Block.pop(block, "ami")
      assert %Literal{value: "ami-abc123"} = popped
      assert length(updated.body) == 1
    end
  end
end

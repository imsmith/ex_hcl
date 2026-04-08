defmodule ExHcl.Parser.CommentAttacherTest do
  @moduledoc """
  Tests for comment attachment to document tree nodes.
  """

  use ExUnit.Case, async: true

  alias ExHcl.Parser.Grammar
  alias ExHcl.{Document, Block, Attr, Comment}

  describe "leading comments" do
    test "comment before a block attaches as leading" do
      input = """
      # This is the web server
      resource "aws_instance" "web" {
        ami = "ami-abc123"
      }
      """

      assert {:ok, %Document{body: [block]}} = Grammar.parse(input)
      assert %Block{type: "resource"} = block
      assert [%Comment{text: "# This is the web server", position: :leading}] = block.comments
    end

    test "comment before an attribute inside a block attaches as leading" do
      input = """
      resource "aws_instance" "web" {
        # AMI for us-east-1
        ami = "ami-abc123"
      }
      """

      assert {:ok, %Document{body: [block]}} = Grammar.parse(input)
      assert %Block{body: [attr]} = block
      assert %Attr{name: "ami"} = attr
      assert [%Comment{text: "# AMI for us-east-1", position: :leading}] = attr.comments
    end
  end

  describe "inline comments" do
    test "comment on same line as attribute attaches as inline" do
      input = """
      resource "aws_instance" "web" {
        ami = "ami-abc123" # pinned version
      }
      """

      assert {:ok, %Document{body: [block]}} = Grammar.parse(input)
      assert %Block{body: [attr]} = block
      assert %Attr{name: "ami"} = attr
      assert [%Comment{text: "# pinned version", position: :inline}] = attr.comments
    end
  end

  describe "floating comments" do
    test "blank line between comment and next node makes it floating" do
      input = """
      resource "aws_instance" "web" {
        # This comment is floating because of blank line below

        instance_type = "t2.micro"
      }
      """

      assert {:ok, %Document{body: [block]}} = Grammar.parse(input)

      # The floating comment should appear in the block body
      floating =
        Enum.filter(block.body, fn
          %Comment{position: :floating} -> true
          _ -> false
        end)

      assert [%Comment{text: "# This comment is floating because of blank line below", position: :floating}] = floating

      # The attribute should not have the comment
      attr = Enum.find(block.body, fn
        %Attr{name: "instance_type"} -> true
        _ -> false
      end)

      assert attr.comments == []
    end
  end

  describe "multiple comments" do
    test "fixture file has correct comment attachments" do
      input = File.read!(Path.join([__DIR__, "..", "..", "fixtures", "comments.hcl"]))
      assert {:ok, %Document{body: body}} = Grammar.parse(input)

      # Top-level: resource block with leading comment
      block = Enum.find(body, fn
        %Block{} -> true
        _ -> false
      end)

      assert %Block{type: "resource", labels: ["aws_instance", "web"]} = block
      assert [%Comment{text: "# This is the web server", position: :leading}] = block.comments

      # Inside the block: ami attr with leading + inline comments
      ami = Enum.find(block.body, fn
        %Attr{name: "ami"} -> true
        _ -> false
      end)

      assert ami != nil
      ami_comments = Enum.sort_by(ami.comments, fn c -> c.position end)
      assert length(ami_comments) == 2

      assert Enum.any?(ami_comments, fn c ->
        c.position == :inline and c.text == "# pinned version"
      end)

      assert Enum.any?(ami_comments, fn c ->
        c.position == :leading and c.text == "# AMI for us-east-1"
      end)

      # Floating comment inside the block
      floating =
        Enum.filter(block.body, fn
          %Comment{position: :floating} -> true
          _ -> false
        end)

      assert [%Comment{text: "# This comment is floating because of blank line below"}] = floating

      # instance_type should have no comments
      instance_type = Enum.find(block.body, fn
        %Attr{name: "instance_type"} -> true
        _ -> false
      end)

      assert instance_type.comments == []
    end

    test "multiple leading comments on same node" do
      input = """
      # First comment
      # Second comment
      name = "hello"
      """

      assert {:ok, %Document{body: [attr]}} = Grammar.parse(input)
      assert %Attr{name: "name"} = attr
      assert length(attr.comments) == 2

      assert Enum.all?(attr.comments, fn c -> c.position == :leading end)

      texts = Enum.map(attr.comments, fn c -> c.text end)
      assert "# First comment" in texts
      assert "# Second comment" in texts
    end
  end

  describe "block comments" do
    test "block comment before a node attaches as leading" do
      input = """
      /* This is a block comment */
      name = "hello"
      """

      assert {:ok, %Document{body: [attr]}} = Grammar.parse(input)
      assert %Attr{name: "name"} = attr
      assert [%Comment{text: "/* This is a block comment */", position: :leading}] = attr.comments
    end
  end

  describe "no comments" do
    test "nodes without comments have empty comment lists" do
      input = """
      name = "hello"
      resource "aws_instance" "web" {
        ami = "ami-abc123"
      }
      """

      assert {:ok, %Document{body: [attr, block]}} = Grammar.parse(input)
      assert attr.comments == []
      assert block.comments == []
      assert hd(block.body).comments == []
    end
  end
end

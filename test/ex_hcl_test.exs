defmodule ExHclTest do
  @moduledoc false
  use ExUnit.Case, async: true

  doctest ExHcl
  doctest ExHcl.Document
  doctest ExHcl.Decoder
  doctest ExHcl.Encoder
  doctest ExHcl.Functions
  doctest ExHcl.Limits
  doctest ExHcl.Parser.Grammar
  doctest ExHcl.Template
  doctest ExHcl.Types

  alias ExHcl.{Attr, Block, Document, Literal, Unevaluated}

  @fixture_path "test/fixtures/terraform.hcl"

  # --- parse/1 ---

  describe "parse/1" do
    test "parses a simple attribute string" do
      assert {:ok, %Document{body: [%Attr{name: "foo"}]}} = ExHcl.parse(~s(foo = "bar"\n))
    end

    test "parses a simple block string" do
      assert {:ok, %Document{body: [%Block{type: "resource", labels: ["aws_instance", "web"]}]}} =
               ExHcl.parse(~s(resource "aws_instance" "web" {}\n))
    end

    test "returns error on invalid syntax" do
      assert {:error, _} = ExHcl.parse("= invalid")
    end

    test "parses the terraform fixture file" do
      content = File.read!(@fixture_path)
      assert {:ok, %Document{body: body}} = ExHcl.parse(content)
      types = Enum.map(body, & &1.type)
      assert "terraform" in types
      assert "provider" in types
      assert "resource" in types
      assert "output" in types
    end
  end

  # --- decode/1 ---

  describe "decode/1" do
    test "decodes simple attributes to a map" do
      input = ~s(region = "us-east-1"\ncount = 3\n)
      assert {:ok, %{"region" => "us-east-1", "count" => 3}} = ExHcl.decode(input)
    end

    test "decodes simple block string to nested map" do
      input = ~s(provider "aws" { region = "us-east-1" }\n)

      assert {:ok, %{"provider" => %{"aws" => %{"region" => "us-east-1"}}}} =
               ExHcl.decode(input)
    end

    test "decodes terraform fixture — provider region" do
      content = File.read!(@fixture_path)
      assert {:ok, result} = ExHcl.decode(content)
      assert get_in(result, ["provider", "aws", "region"]) == "us-east-1"
    end

    test "decodes terraform fixture — resource ami" do
      content = File.read!(@fixture_path)
      assert {:ok, result} = ExHcl.decode(content)
      assert get_in(result, ["resource", "aws_instance", "web", "ami"]) == "ami-abc123"
    end

    test "decodes terraform fixture — required_version" do
      content = File.read!(@fixture_path)
      assert {:ok, result} = ExHcl.decode(content)
      assert get_in(result, ["terraform", "required_version"]) == ">= 1.0"
    end

    test "decodes terraform fixture — output value is Unevaluated (cross-reference)" do
      content = File.read!(@fixture_path)
      assert {:ok, result} = ExHcl.decode(content)
      value = get_in(result, ["output", "instance_id", "value"])
      assert %Unevaluated{source: "aws_instance.web.id"} = value
    end

    test "returns error on invalid input" do
      assert {:error, _} = ExHcl.decode("= bad")
    end
  end

  # --- encode/1 ---

  describe "encode/1" do
    test "encodes a document to a string" do
      {:ok, doc} = ExHcl.parse(~s(name = "hello"\n))
      assert {:ok, output} = ExHcl.encode(doc)
      assert is_binary(output)
      assert output =~ "name"
      assert output =~ "hello"
    end

    test "round-trip: parse → encode → re-parse yields equivalent document" do
      input = ~s(name = "hello"\ncount = 42\n)
      {:ok, doc1} = ExHcl.parse(input)
      {:ok, encoded} = ExHcl.encode(doc1)
      {:ok, doc2} = ExHcl.parse(encoded)
      assert doc1 == doc2
    end

    test "round-trip preserves block structure" do
      input = ~s(provider "aws" {\n  region = "us-east-1"\n}\n)
      {:ok, doc1} = ExHcl.parse(input)
      {:ok, encoded} = ExHcl.encode(doc1)
      {:ok, doc2} = ExHcl.parse(encoded)
      assert doc1 == doc2
    end
  end

  # --- encode_to_iodata/1 ---

  describe "encode_to_iodata/1" do
    test "returns iodata that converts to the same string as encode/1" do
      {:ok, doc} = ExHcl.parse(~s(foo = "bar"\n))
      {:ok, iodata} = ExHcl.encode_to_iodata(doc)
      {:ok, string} = ExHcl.encode(doc)
      assert IO.iodata_to_binary(iodata) == string
    end
  end

  # --- walk/2 ---

  describe "walk/2" do
    test "applies fun to each top-level attr" do
      {:ok, doc} = ExHcl.parse(~s(name = "hello"\ncount = 42\n))

      result =
        ExHcl.walk(doc, fn
          %Attr{name: "name"} = attr -> %{attr | expr: %Literal{value: "world", raw: "\"world\""}}
          node -> node
        end)

      assert %Document{body: [%Attr{name: "name", expr: %Literal{value: "world"}}, _]} = result
    end

    test "recurses into block bodies" do
      {:ok, doc} = ExHcl.parse(~s(provider "aws" {\n  region = "us-east-1"\n}\n))

      result =
        ExHcl.walk(doc, fn
          %Attr{name: "region"} = attr ->
            %{attr | expr: %Literal{value: "eu-west-1", raw: "\"eu-west-1\""}}

          node ->
            node
        end)

      [%Block{body: [%Attr{name: "region", expr: %Literal{value: "eu-west-1"}}]}] = result.body
    end

    test "identity walk returns equivalent document" do
      {:ok, doc} = ExHcl.parse(~s(name = "hello"\n))
      result = ExHcl.walk(doc, & &1)
      assert result == doc
    end
  end

  # --- get_in / put_in on parsed document ---

  describe "get_in / put_in on Document" do
    test "get_in retrieves an attribute's expr node" do
      {:ok, doc} = ExHcl.parse(~s(region = "us-east-1"\n))
      # Access returns the raw expr node, not the decoded value
      assert %Literal{value: "us-east-1"} = get_in(doc, ["region"])
    end

    test "get_in traverses into a block by type then label" do
      {:ok, doc} = ExHcl.parse(~s(provider "aws" {\n  region = "us-east-1"\n}\n))
      # Access traverses the AST: block type → label → attr expr
      assert %Literal{value: "us-east-1"} = get_in(doc, ["provider", "aws", "region"])
    end

    test "put_in updates an attribute value" do
      {:ok, doc} = ExHcl.parse(~s(region = "us-east-1"\n))
      updated = put_in(doc, ["region"], %Literal{value: "us-west-2", raw: "\"us-west-2\""})
      assert get_in(updated, ["region"]) == %Literal{value: "us-west-2", raw: "\"us-west-2\""}
    end
  end

  # --- to_template and fill_template are implemented ---

  describe "templating functions" do
    test "to_template returns template doc and variables map" do
      {:ok, doc} = ExHcl.parse(~s(x = 1\n))
      {tmpl, vars} = ExHcl.to_template(doc)
      assert %ExHcl.Document{} = tmpl
      assert %{["x"] => %{type: :number, example: 1}} = vars
    end

    test "fill_template populates template variables" do
      {:ok, doc} = ExHcl.parse(~s(x = 1\n))
      {tmpl, _vars} = ExHcl.to_template(doc)
      assert {:ok, filled} = ExHcl.fill_template(tmpl, %{"x" => 42})
      assert %ExHcl.Document{} = filled
    end
  end

  # --- end-to-end integration tests ---

  describe "end-to-end" do
    test "parse → decode → modify → encode round trip" do
      content = File.read!(@fixture_path)

      # Parse
      {:ok, doc} = ExHcl.parse(content)
      assert %Document{body: body} = doc
      assert length(body) >= 4

      # Decode and verify specific values
      {:ok, decoded} = ExHcl.decode(content)
      assert get_in(decoded, ["resource", "aws_instance", "web", "ami"]) == "ami-abc123"
      assert get_in(decoded, ["provider", "aws", "region"]) == "us-east-1"
      assert get_in(decoded, ["resource", "aws_instance", "web", "instance_type"]) == "t2.micro"

      # Walk the document tree to modify the ami value
      modified =
        ExHcl.walk(doc, fn
          %Attr{name: "ami"} = attr ->
            %{attr | expr: %Literal{value: "ami-xyz789", raw: "\"ami-xyz789\""}}

          node ->
            node
        end)

      # Encode the modified tree
      {:ok, encoded} = ExHcl.encode(modified)
      assert is_binary(encoded)
      assert encoded =~ "ami-xyz789"
      refute encoded =~ "ami-abc123"

      # Re-parse and decode the encoded output
      {:ok, re_decoded} = ExHcl.decode(encoded)

      # Verify the ami was changed
      assert get_in(re_decoded, ["resource", "aws_instance", "web", "ami"]) == "ami-xyz789"

      # Verify other values preserved
      assert get_in(re_decoded, ["provider", "aws", "region"]) == "us-east-1"

      assert get_in(re_decoded, ["resource", "aws_instance", "web", "instance_type"]) ==
               "t2.micro"

      assert get_in(re_decoded, ["terraform", "required_version"]) == ">= 1.0"
    end

    test "template round trip" do
      input = ~s(provider "aws" {\n  region = "us-east-1"\n}\n)
      {:ok, doc} = ExHcl.parse(input)

      # Convert to template
      {tmpl, vars} = ExHcl.to_template(doc)
      assert %Document{} = tmpl

      # Verify variables map has expected entries
      assert Map.has_key?(vars, ["provider", "aws", "region"])
      assert %{type: :string, example: "us-east-1"} = vars[["provider", "aws", "region"]]

      # Fill template with the original values
      {:ok, filled} = ExHcl.fill_template(tmpl, %{"provider_aws_region" => "us-east-1"})
      assert %Document{} = filled

      # Encode and re-decode
      {:ok, encoded} = ExHcl.encode(filled)
      {:ok, re_decoded} = ExHcl.decode(encoded)

      # Verify values are preserved
      assert get_in(re_decoded, ["provider", "aws", "region"]) == "us-east-1"
    end

    test "JSON syntax round trip" do
      json_content = File.read!("test/fixtures/simple.hcl.json")

      # Parse with explicit JSON format (auto-detect requires {"  on same line)
      {:ok, doc} = ExHcl.parse(json_content, format: :json)
      assert %Document{} = doc

      # Decode and verify values
      {:ok, decoded} = ExHcl.decode(json_content, format: :json)
      assert get_in(decoded, ["resource", "aws_instance", "web", "ami"]) == "ami-abc123"
      assert get_in(decoded, ["resource", "aws_instance", "web", "instance_type"]) == "t2.micro"
      assert get_in(decoded, ["resource", "aws_instance", "web", "count"]) == 3

      # Encode to HCL text (not JSON — our encoder always produces native HCL)
      {:ok, hcl_output} = ExHcl.encode(doc)
      assert is_binary(hcl_output)
      assert hcl_output =~ "ami"
      assert hcl_output =~ "t2.micro"

      # Re-parse the native HCL output
      {:ok, re_doc} = ExHcl.parse(hcl_output)
      assert %Document{} = re_doc

      # Verify structural equivalence via decode
      {:ok, re_decoded} = ExHcl.decode(hcl_output)
      assert get_in(re_decoded, ["resource", "aws_instance", "web", "ami"]) == "ami-abc123"

      assert get_in(re_decoded, ["resource", "aws_instance", "web", "instance_type"]) ==
               "t2.micro"

      assert get_in(re_decoded, ["resource", "aws_instance", "web", "count"]) == 3
    end

    test "Access and Enumerable together" do
      content = File.read!(@fixture_path)
      {:ok, doc} = ExHcl.parse(content)

      # Use Enum.filter to find all blocks of type "resource"
      resource_blocks =
        Enum.filter(doc, fn
          %Block{type: "resource"} -> true
          _ -> false
        end)

      assert length(resource_blocks) >= 1
      assert %Block{type: "resource", labels: ["aws_instance", "web"]} = hd(resource_blocks)

      # Use get_in to access nested values
      assert %Literal{value: "ami-abc123"} =
               get_in(doc, ["resource", "aws_instance", "web", "ami"])

      # Use put_in to modify a value
      updated =
        put_in(
          doc,
          ["resource", "aws_instance", "web", "ami"],
          %Literal{value: "ami-new456", raw: "\"ami-new456\""}
        )

      # Verify the modification worked
      assert %Literal{value: "ami-new456"} =
               get_in(updated, ["resource", "aws_instance", "web", "ami"])

      # Verify other values untouched
      assert %Literal{value: "t2.micro"} =
               get_in(updated, ["resource", "aws_instance", "web", "instance_type"])
    end

    test "comments survive round trip" do
      content = File.read!("test/fixtures/comments.hcl")

      # Parse
      {:ok, doc} = ExHcl.parse(content)
      assert %Document{} = doc

      # Encode it back
      {:ok, encoded} = ExHcl.encode(doc)
      assert is_binary(encoded)

      # Verify comments appear in the output text
      assert encoded =~ "This is the web server"
      assert encoded =~ "AMI for us-east-1"
      assert encoded =~ "pinned version"
    end
  end
end

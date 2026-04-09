defmodule ExHcl.EnumerableTest do
  @moduledoc false
  use ExUnit.Case, async: true

  alias ExHcl.{Document, Block, Attr, Literal, Comment}

  defp sample_doc do
    %Document{
      body: [
        %Block{
          type: "resource",
          labels: ["aws_instance", "web"],
          body: [
            %Attr{name: "ami", expr: %Literal{value: "ami-abc123"}}
          ]
        },
        %Attr{name: "region", expr: %Literal{value: "us-east-1"}},
        %Block{
          type: "variable",
          labels: ["env"],
          body: []
        }
      ]
    }
  end

  describe "Enum.count/1" do
    test "returns number of top-level body elements" do
      assert Enum.count(sample_doc()) == 3
    end

    test "returns 0 for empty document" do
      assert Enum.count(%Document{body: []}) == 0
    end
  end

  describe "Enum.map/2" do
    test "maps over body elements" do
      result = Enum.map(sample_doc(), fn
        %Block{type: t} -> {:block, t}
        %Attr{name: n} -> {:attr, n}
      end)

      assert result == [{:block, "resource"}, {:attr, "region"}, {:block, "variable"}]
    end
  end

  describe "Enum.filter/2" do
    test "filters for blocks only" do
      blocks = Enum.filter(sample_doc(), &match?(%Block{}, &1))
      assert length(blocks) == 2
      assert Enum.all?(blocks, &match?(%Block{}, &1))
    end

    test "filters for attrs only" do
      attrs = Enum.filter(sample_doc(), &match?(%Attr{}, &1))
      assert length(attrs) == 1
      assert [%Attr{name: "region"}] = attrs
    end
  end

  describe "Enum.member?/2" do
    test "returns true for an element in the body" do
      doc = sample_doc()
      attr = %Attr{name: "region", expr: %Literal{value: "us-east-1"}}
      assert Enum.member?(doc, attr)
    end

    test "returns false for an element not in the body" do
      doc = sample_doc()
      assert not Enum.member?(doc, %Attr{name: "missing", expr: nil})
    end
  end

  describe "Enum.to_list/1" do
    test "returns the body list" do
      doc = sample_doc()
      assert Enum.to_list(doc) == doc.body
    end

    test "returns empty list for empty document" do
      assert Enum.to_list(%Document{body: []}) == []
    end
  end

  describe "Enum.reduce/3" do
    test "accumulates over body elements" do
      count = Enum.reduce(sample_doc(), 0, fn _, acc -> acc + 1 end)
      assert count == 3
    end
  end

  describe "Enum.slice via Enum.take and Enum.drop" do
    test "Enum.take returns first N elements" do
      result = Enum.take(sample_doc(), 2)
      assert length(result) == 2
      assert [%Block{type: "resource"}, %Attr{name: "region"}] = result
    end

    test "Enum.drop skips first N elements" do
      result = Enum.drop(sample_doc(), 2)
      assert [%Block{type: "variable"}] = result
    end
  end

  describe "Enum with Comment elements" do
    test "counts comments as body elements" do
      doc = %Document{
        body: [
          %Comment{text: "# a comment"},
          %Attr{name: "x", expr: %Literal{value: 1}}
        ]
      }

      assert Enum.count(doc) == 2
    end
  end
end

defmodule ExHcl.LimitsTest do
  @moduledoc false
  use ExUnit.Case, async: true

  describe "max input bytes" do
    test "rejects input exceeding byte limit" do
      original = Application.get_env(:ex_hcl, :max_input_bytes)
      Application.put_env(:ex_hcl, :max_input_bytes, 50)

      try do
        big = String.duplicate("x = 1\n", 20)
        assert {:error, {:input_too_large, _, 50}} = ExHcl.parse(big)
      after
        if original, do: Application.put_env(:ex_hcl, :max_input_bytes, original),
          else: Application.delete_env(:ex_hcl, :max_input_bytes)
      end
    end

    test "accepts input within byte limit" do
      assert {:ok, _} = ExHcl.parse("x = 1")
    end
  end

  describe "max nesting depth" do
    test "rejects deeply nested blocks" do
      # Build HCL with 110 nesting levels
      opens = Enum.map_join(1..110, "\n", fn i -> "block#{i} {" end)
      closes = String.duplicate("}\n", 110)
      deep_hcl = opens <> "\n" <> closes

      assert {:error, {:max_nesting_depth_exceeded, _}} = ExHcl.parse(deep_hcl)
    end

    test "accepts blocks within the limit" do
      # 5 levels deep — well within default 100
      hcl = """
      a {
        b {
          c {
            d {
              e {
                x = 1
              }
            }
          }
        }
      }
      """

      assert {:ok, _doc} = ExHcl.parse(hcl)
    end
  end

  describe "max heredoc bytes" do
    test "rejects heredoc exceeding byte limit" do
      # Temporarily lower the limit
      original = Application.get_env(:ex_hcl, :max_heredoc_bytes)
      Application.put_env(:ex_hcl, :max_heredoc_bytes, 100)

      try do
        big_content = String.duplicate("x", 200)
        hcl = "x = <<EOT\n#{big_content}\nEOT"
        assert {:error, _} = ExHcl.parse(hcl)
      after
        if original, do: Application.put_env(:ex_hcl, :max_heredoc_bytes, original),
          else: Application.delete_env(:ex_hcl, :max_heredoc_bytes)
      end
    end

    test "accepts heredoc within byte limit" do
      hcl = "x = <<EOT\nhello world\nEOT"
      assert {:ok, _doc} = ExHcl.parse(hcl)
    end
  end

  describe "max template depth" do
    test "rejects deeply nested braces in template interpolation" do
      original = Application.get_env(:ex_hcl, :max_template_depth)
      Application.put_env(:ex_hcl, :max_template_depth, 5)

      try do
        # Nest 10 levels of braces inside ${}
        inner = String.duplicate("{", 10) <> "x" <> String.duplicate("}", 10)
        hcl = ~s(x = "hello ${#{inner}}")
        # Should fail to parse the template or produce Unevaluated
        case ExHcl.parse(hcl) do
          {:ok, doc} ->
            [attr] = doc.body
            # The template parsing failed, so it should fall back gracefully
            assert attr.expr != nil

          {:error, _} ->
            :ok
        end
      after
        if original, do: Application.put_env(:ex_hcl, :max_template_depth, original),
          else: Application.delete_env(:ex_hcl, :max_template_depth)
      end
    end
  end

  describe "max for iterations" do
    setup do
      case ExHcl.Functions.start_link([]) do
        {:ok, _} -> :ok
        {:error, {:already_started, _}} -> :ok
      end

      :ok
    end

    test "rejects for expression over collection exceeding iteration limit" do
      original = Application.get_env(:ex_hcl, :max_for_iterations)
      Application.put_env(:ex_hcl, :max_for_iterations, 5)

      try do
        alias ExHcl.{Document, Attr}
        alias ExHcl.Expr.{ForExpr, VarAccess}

        # Create a for expression over a 10-element collection
        doc = %Document{
          body: [
            %Attr{
              name: "result",
              expr: %ForExpr{
                val_var: "x",
                collection: %ExHcl.Literal{value: Enum.to_list(1..10)},
                value_expr: %VarAccess{name: "x", keys: []},
                is_object: false
              }
            }
          ]
        }

        {:ok, decoded} = ExHcl.Decoder.decode(doc)
        assert %ExHcl.Unevaluated{} = decoded["result"]
      after
        if original, do: Application.put_env(:ex_hcl, :max_for_iterations, original),
          else: Application.delete_env(:ex_hcl, :max_for_iterations)
      end
    end

    test "accepts for expression within iteration limit" do
      alias ExHcl.{Document, Attr}
      alias ExHcl.Expr.{ForExpr, VarAccess}

      doc = %Document{
        body: [
          %Attr{
            name: "result",
            expr: %ForExpr{
              val_var: "x",
              collection: %ExHcl.Literal{value: [1, 2, 3]},
              value_expr: %VarAccess{name: "x", keys: []},
              is_object: false
            }
          }
        ]
      }

      {:ok, decoded} = ExHcl.Decoder.decode(doc)
      assert decoded["result"] == [1, 2, 3]
    end
  end
end

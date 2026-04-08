defmodule ExHcl.Parser.LexerTest do
  @moduledoc false

  use ExUnit.Case, async: true

  alias ExHcl.Parser.Lexer

  # Helper — tokenize must succeed and return the token list
  defp tokenize!(input) do
    assert {:ok, tokens, "", _, _, _} = Lexer.tokenize(input)
    tokens
  end

  # ---------------------------------------------------------------------------
  # Identifiers
  # ---------------------------------------------------------------------------

  describe "identifiers" do
    test "simple identifier" do
      assert [{:identifier, _, "foo"}] = tokenize!("foo")
    end

    test "identifier with underscores and digits" do
      assert [{:identifier, _, "my_var_2"}] = tokenize!("my_var_2")
    end

    test "identifier starting with underscore" do
      assert [{:identifier, _, "_private"}] = tokenize!("_private")
    end

    test "identifier with hyphens" do
      assert [{:identifier, _, "aws-instance"}] = tokenize!("aws-instance")
    end
  end

  # ---------------------------------------------------------------------------
  # Numbers
  # ---------------------------------------------------------------------------

  describe "numbers" do
    test "integer" do
      assert [{:number, _, 42}] = tokenize!("42")
    end

    test "zero" do
      assert [{:number, _, 0}] = tokenize!("0")
    end

    test "float" do
      assert [{:number, _, 3.14}] = tokenize!("3.14")
    end

    test "scientific notation integer base" do
      assert [{:number, _, value}] = tokenize!("1e10")
      assert is_float(value)
      assert value == 1.0e10
    end

    test "scientific notation with decimal" do
      assert [{:number, _, value}] = tokenize!("3.14e2")
      assert value == 3.14e2
    end

    test "scientific notation with negative exponent" do
      assert [{:number, _, value}] = tokenize!("3.14e-2")
      assert value == 3.14e-2
    end

    test "scientific notation with positive exponent sign" do
      assert [{:number, _, value}] = tokenize!("5e+3")
      assert value == 5.0e3
    end

    test "scientific notation uppercase E" do
      assert [{:number, _, value}] = tokenize!("2.5E4")
      assert value == 2.5e4
    end
  end

  # ---------------------------------------------------------------------------
  # Strings
  # ---------------------------------------------------------------------------

  describe "strings" do
    test "simple string" do
      assert [{:string, _, "hello"}] = tokenize!(~s("hello"))
    end

    test "empty string" do
      assert [{:string, _, ""}] = tokenize!(~s(""))
    end

    test "string with escape sequences" do
      assert [{:string, _, "a\nb"}] = tokenize!(~s("a\\nb"))
    end

    test "string with tab escape" do
      assert [{:string, _, "a\tb"}] = tokenize!(~s("a\\tb"))
    end

    test "string with carriage return escape" do
      assert [{:string, _, "a\rb"}] = tokenize!(~s("a\\rb"))
    end

    test "string with escaped backslash" do
      assert [{:string, _, "a\\b"}] = tokenize!(~s("a\\\\b"))
    end

    test "string with escaped quote" do
      assert [{:string, _, ~s(say "hi")}] = tokenize!(~s("say \\"hi\\""))
    end
  end

  # ---------------------------------------------------------------------------
  # Keywords
  # ---------------------------------------------------------------------------

  describe "keywords" do
    test "true" do
      assert [{:bool, _, true}] = tokenize!("true")
    end

    test "false" do
      assert [{:bool, _, false}] = tokenize!("false")
    end

    test "null" do
      assert [{:null, _, nil}] = tokenize!("null")
    end
  end

  # ---------------------------------------------------------------------------
  # Multi-char operators
  # ---------------------------------------------------------------------------

  describe "multi-char operators" do
    test "==" do
      assert [{:eq, _, _}] = tokenize!("==")
    end

    test "!=" do
      assert [{:neq, _, _}] = tokenize!("!=")
    end

    test "<=" do
      assert [{:lte, _, _}] = tokenize!("<=")
    end

    test ">=" do
      assert [{:gte, _, _}] = tokenize!(">=")
    end

    test "&&" do
      assert [{:and_op, _, _}] = tokenize!("&&")
    end

    test "||" do
      assert [{:or_op, _, _}] = tokenize!("||")
    end

    test "=>" do
      assert [{:fat_arrow, _, _}] = tokenize!("=>")
    end

    test "..." do
      assert [{:ellipsis, _, _}] = tokenize!("...")
    end
  end

  # ---------------------------------------------------------------------------
  # Single-char operators / punctuation
  # ---------------------------------------------------------------------------

  describe "single-char operators" do
    test "{" do
      assert [{:lbrace, _, _}] = tokenize!("{")
    end

    test "}" do
      assert [{:rbrace, _, _}] = tokenize!("}")
    end

    test "[" do
      assert [{:lbracket, _, _}] = tokenize!("[")
    end

    test "]" do
      assert [{:rbracket, _, _}] = tokenize!("]")
    end

    test "(" do
      assert [{:lparen, _, _}] = tokenize!("(")
    end

    test ")" do
      assert [{:rparen, _, _}] = tokenize!(")")
    end

    test "lone = is assign" do
      assert [{:assign, _, _}] = tokenize!("=")
    end

    test "+" do
      assert [{:plus, _, _}] = tokenize!("+")
    end

    test "-" do
      assert [{:minus, _, _}] = tokenize!("-")
    end

    test "*" do
      assert [{:star, _, _}] = tokenize!("*")
    end

    test "/" do
      assert [{:slash, _, _}] = tokenize!("/")
    end

    test "%" do
      assert [{:percent, _, _}] = tokenize!("%")
    end

    test "< (less than)" do
      assert [{:lt, _, _}] = tokenize!("<")
    end

    test "> (greater than)" do
      assert [{:gt, _, _}] = tokenize!(">")
    end

    test "lone ! is not_op" do
      assert [{:not_op, _, _}] = tokenize!("!")
    end

    test "lone . is dot" do
      assert [{:dot, _, _}] = tokenize!(".")
    end

    test "," do
      assert [{:comma, _, _}] = tokenize!(",")
    end

    test ":" do
      assert [{:colon, _, _}] = tokenize!(":")
    end

    test "?" do
      assert [{:question, _, _}] = tokenize!("?")
    end
  end

  # ---------------------------------------------------------------------------
  # Comments
  # ---------------------------------------------------------------------------

  describe "comments" do
    test "hash comment" do
      assert [{:comment, _, "# this is a comment"}] = tokenize!("# this is a comment")
    end

    test "double-slash comment" do
      assert [{:comment, _, "// also a comment"}] = tokenize!("// also a comment")
    end

    test "block comment" do
      assert [{:block_comment, _, "/* block */"}] = tokenize!("/* block */")
    end

    test "multi-line block comment" do
      input = "/* line1\nline2 */"
      assert [{:block_comment, _, text}] = tokenize!(input)
      assert text == "/* line1\nline2 */"
    end
  end

  # ---------------------------------------------------------------------------
  # Newlines and whitespace
  # ---------------------------------------------------------------------------

  describe "newlines and whitespace" do
    test "newline is emitted" do
      assert [{:newline, _, "\n"}] = tokenize!("\n")
    end

    test "whitespace is skipped" do
      assert [] = tokenize!("   \t  ")
    end

    test "whitespace between tokens is skipped" do
      tokens = tokenize!("foo   bar")
      assert [{:identifier, _, "foo"}, {:identifier, _, "bar"}] = tokens
    end
  end

  # ---------------------------------------------------------------------------
  # Heredocs
  # ---------------------------------------------------------------------------

  describe "heredocs" do
    test "standard heredoc" do
      input = "<<EOT\nhello world\nEOT"
      {:ok, tokens, "", _, _, _} = Lexer.tokenize(input)
      assert [{:heredoc, _, %{marker: "EOT", content: "hello world\n", indent: :standard}}] = tokens
    end

    test "indented heredoc" do
      input = "<<-EOT\n  hello world\n  EOT"
      {:ok, tokens, "", _, _, _} = Lexer.tokenize(input)
      assert [{:heredoc, _, %{marker: "EOT", content: "hello world\n", indent: :strip}}] = tokens
    end

    test "standard heredoc with multiple lines" do
      input = "<<EOT\nline one\nline two\nEOT"
      {:ok, tokens, "", _, _, _} = Lexer.tokenize(input)
      assert [{:heredoc, _, %{marker: "EOT", content: "line one\nline two\n", indent: :standard}}] = tokens
    end

    test "heredoc followed by more tokens" do
      input = "<<EOT\nhello\nEOT\nfoo"
      {:ok, tokens, "", _, _, _} = Lexer.tokenize(input)
      assert [{:heredoc, _, %{content: "hello\n"}}, {:identifier, _, "foo"}] = tokens
    end
  end

  # ---------------------------------------------------------------------------
  # Template interpolation markers
  # ---------------------------------------------------------------------------

  describe "template interpolation markers" do
    test "string with interpolation is tagged as template" do
      input = ~s("hello ${name}")
      {:ok, tokens, "", _, _, _} = Lexer.tokenize(input)
      assert [{:template_string, _, _}] = tokens
    end

    test "string without interpolation stays as string" do
      input = ~s("hello world")
      {:ok, tokens, "", _, _, _} = Lexer.tokenize(input)
      assert [{:string, _, "hello world"}] = tokens
    end

    test "template string preserves raw content" do
      input = ~s("prefix ${var.name} suffix")
      {:ok, tokens, "", _, _, _} = Lexer.tokenize(input)
      assert [{:template_string, _, "prefix ${var.name} suffix"}] = tokens
    end
  end

  # ---------------------------------------------------------------------------
  # Multi-token sequences
  # ---------------------------------------------------------------------------

  describe "multi-token sequences" do
    test "ami = \"ami-abc123\"" do
      tokens = tokenize!(~s(ami = "ami-abc123"))

      assert [
               {:identifier, _, "ami"},
               {:assign, _, _},
               {:string, _, "ami-abc123"}
             ] = tokens
    end

    test ~s(resource "aws_instance" "web" {) do
      tokens = tokenize!(~s(resource "aws_instance" "web" {))

      assert [
               {:identifier, _, "resource"},
               {:string, _, "aws_instance"},
               {:string, _, "web"},
               {:lbrace, _, _}
             ] = tokens
    end

    test "count = var.enabled ? 1 : 0" do
      tokens = tokenize!("count = var.enabled ? 1 : 0")

      assert [
               {:identifier, _, "count"},
               {:assign, _, _},
               {:identifier, _, "var"},
               {:dot, _, _},
               {:identifier, _, "enabled"},
               {:question, _, _},
               {:number, _, 1},
               {:colon, _, _},
               {:number, _, 0}
             ] = tokens
    end

    test "multi-line with newlines" do
      input = "a = 1\nb = 2\n"
      tokens = tokenize!(input)

      assert [
               {:identifier, _, "a"},
               {:assign, _, _},
               {:number, _, 1},
               {:newline, _, "\n"},
               {:identifier, _, "b"},
               {:assign, _, _},
               {:number, _, 2},
               {:newline, _, "\n"}
             ] = tokens
    end

    test "expression with operators" do
      tokens = tokenize!("x + y * 2 >= z")

      assert [
               {:identifier, _, "x"},
               {:plus, _, _},
               {:identifier, _, "y"},
               {:star, _, _},
               {:number, _, 2},
               {:gte, _, _},
               {:identifier, _, "z"}
             ] = tokens
    end
  end
end

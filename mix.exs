defmodule ExHcl.MixProject do
  @moduledoc false
  use Mix.Project

  def project do
    [
      app: :ex_hcl,
      version: "0.1.0",
      elixir: "~> 1.16",
      start_permanent: Mix.env() == :prod,
      deps: deps(),
      licenses: ["AGPL-3.0-only"],
      description: "HCL2 parser, encoder, and manipulation library for Elixir",
      docs: docs()
    ]
  end

  def application do
    [
      extra_applications: [:logger]
    ]
  end

  defp deps do
    [
      {:nimble_parsec, "~> 1.4"},
      {:jason, "~> 1.4"},
      {:ex_doc, "~> 0.34", only: :dev, runtime: false}
    ]
  end

  defp docs do
    [
      main: "ExHcl",
      extras: ["docs/guide.md", "demo.livemd"],
      groups_for_modules: [
        "Data Model": [
          ExHcl.Document,
          ExHcl.Block,
          ExHcl.Attr,
          ExHcl.Comment,
          ExHcl.Literal,
          ExHcl.Unevaluated
        ],
        Expressions: [
          ExHcl.Expr.BinaryOp,
          ExHcl.Expr.Conditional,
          ExHcl.Expr.ForExpr,
          ExHcl.Expr.FuncCall,
          ExHcl.Expr.GetAttr,
          ExHcl.Expr.Index,
          ExHcl.Expr.Splat,
          ExHcl.Expr.TemplateExpr,
          ExHcl.Expr.UnaryOp,
          ExHcl.Expr.VarAccess
        ],
        Parser: [
          ExHcl.Parser.Grammar,
          ExHcl.Parser.Lexer,
          ExHcl.Parser.CommentAttacher
        ],
        Pipeline: [
          ExHcl.Decoder,
          ExHcl.Encoder,
          ExHcl.Template,
          ExHcl.Json,
          ExHcl.Types
        ]
      ]
    ]
  end
end

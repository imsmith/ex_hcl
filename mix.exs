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
      description: "HCL2 parser, encoder, and manipulation library for Elixir"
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
      {:jason, "~> 1.4"}
    ]
  end
end

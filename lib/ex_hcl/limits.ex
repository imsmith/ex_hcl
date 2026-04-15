defmodule ExHcl.Limits do
  @moduledoc """
  Configurable resource limits for parsing and evaluation.

  These defaults prevent denial-of-service from crafted input.
  Override via application config:

      config :ex_hcl,
        max_input_bytes: 10_485_760,
        max_nesting_depth: 100,
        max_expr_depth: 100,
        max_heredoc_bytes: 10_485_760,
        max_for_iterations: 100_000,
        max_template_depth: 100
  """

  @default_max_input_bytes 10_485_760
  @default_max_nesting_depth 100
  @default_max_heredoc_bytes 10_485_760
  @default_max_for_iterations 100_000
  @default_max_expr_depth 100
  @default_max_template_depth 100

  @doc """
  Maximum input size in bytes for `ExHcl.parse/2`.

  ## Examples

      iex> ExHcl.Limits.max_input_bytes()
      10_485_760

  """
  @spec max_input_bytes() :: pos_integer()
  def max_input_bytes do
    Application.get_env(:ex_hcl, :max_input_bytes, @default_max_input_bytes)
  end

  @doc """
  Maximum nesting depth for blocks and expressions.

  ## Examples

      iex> ExHcl.Limits.max_nesting_depth()
      100

  """
  @spec max_nesting_depth() :: pos_integer()
  def max_nesting_depth do
    Application.get_env(:ex_hcl, :max_nesting_depth, @default_max_nesting_depth)
  end

  @doc """
  Maximum heredoc content size in bytes.

  ## Examples

      iex> ExHcl.Limits.max_heredoc_bytes()
      10_485_760

  """
  @spec max_heredoc_bytes() :: pos_integer()
  def max_heredoc_bytes do
    Application.get_env(:ex_hcl, :max_heredoc_bytes, @default_max_heredoc_bytes)
  end

  @doc """
  Maximum iterations for `for` expression evaluation.

  ## Examples

      iex> ExHcl.Limits.max_for_iterations()
      100_000

  """
  @spec max_for_iterations() :: pos_integer()
  def max_for_iterations do
    Application.get_env(:ex_hcl, :max_for_iterations, @default_max_for_iterations)
  end

  @doc """
  Maximum recursion depth for expression parsing.

  ## Examples

      iex> ExHcl.Limits.max_expr_depth()
      100

  """
  @spec max_expr_depth() :: pos_integer()
  def max_expr_depth do
    Application.get_env(:ex_hcl, :max_expr_depth, @default_max_expr_depth)
  end

  @doc """
  Maximum brace nesting depth in template interpolations.

  ## Examples

      iex> ExHcl.Limits.max_template_depth()
      100

  """
  @spec max_template_depth() :: pos_integer()
  def max_template_depth do
    Application.get_env(:ex_hcl, :max_template_depth, @default_max_template_depth)
  end
end

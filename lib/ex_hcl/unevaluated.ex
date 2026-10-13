defmodule ExHcl.Unevaluated do
  @moduledoc """
  Wraps an expression that has not yet been evaluated.

  `source` holds the raw source text of the expression.  `node` holds the
  parsed AST node (e.g. `ExHcl.Expr.VarAccess`) that will be evaluated in a
  later pipeline stage once variable bindings are available.
  """

  @enforce_keys []
  defstruct source: nil, node: nil

  @type t :: %__MODULE__{
          source: String.t() | nil,
          node: ExHcl.expr() | nil
        }
end

defimpl Inspect, for: ExHcl.Unevaluated do
  def inspect(%ExHcl.Unevaluated{source: source}, _opts) do
    "#ExHcl.Unevaluated<#{source || "?"}>"
  end
end

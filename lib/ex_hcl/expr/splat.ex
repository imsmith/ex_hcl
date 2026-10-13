defmodule ExHcl.Expr.Splat do
  @moduledoc """
  Represents a splat expression in HCL2.

  `expr` is the expression node being splatted.
  `type` is `:attr` for the attribute-only splat (`.*`) or `:full`
  for the full splat (`[*]`).
  `each` is the expression node applied to each element of the result
  (e.g. a chain of `GetAttr` or `Index` traversals).
  """

  @enforce_keys []
  defstruct expr: nil, type: :attr, each: nil

  @type t :: %__MODULE__{
          expr: ExHcl.expr(),
          type: :attr | :full,
          each: ExHcl.expr()
        }
end

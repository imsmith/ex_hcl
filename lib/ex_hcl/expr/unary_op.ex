defmodule ExHcl.Expr.UnaryOp do
  @moduledoc """
  Represents a unary operation expression in HCL2.

  `op` is the operator as an atom (e.g. `:-`, `:!`).
  `operand` is the operand expression node.
  """

  @enforce_keys []
  defstruct op: nil, operand: nil

  @type t :: %__MODULE__{
          op: atom() | nil,
          operand: ExHcl.expr()
        }
end

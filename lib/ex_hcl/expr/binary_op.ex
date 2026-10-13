defmodule ExHcl.Expr.BinaryOp do
  @moduledoc """
  Represents a binary operation expression in HCL2.

  `op` is the operator as an atom (e.g. `:+`, `:-`, `:==`, `:&&`).
  `left` and `right` are the operand expression nodes.
  """

  @enforce_keys []
  defstruct op: nil, left: nil, right: nil

  @type t :: %__MODULE__{
          op: atom() | nil,
          left: ExHcl.expr(),
          right: ExHcl.expr()
        }
end

defmodule ExHcl.Expr.Conditional do
  @moduledoc """
  Represents a conditional (ternary) expression in HCL2.

  `condition` is the boolean expression node.
  `true_expr` is the expression evaluated when the condition is true.
  `false_expr` is the expression evaluated when the condition is false.
  """

  @enforce_keys []
  defstruct condition: nil, true_expr: nil, false_expr: nil

  @type t :: %__MODULE__{
          condition: ExHcl.expr(),
          true_expr: ExHcl.expr(),
          false_expr: ExHcl.expr()
        }
end

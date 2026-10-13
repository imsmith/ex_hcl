defmodule ExHcl.Expr.FuncCall do
  @moduledoc """
  Represents a function call expression in HCL2.

  `name` is the function name as a string.
  `args` is the list of argument expression nodes.
  `expand_final` indicates whether the final argument should be expanded
  with the `...` operator (variadic expansion).
  """

  @enforce_keys []
  defstruct name: "", args: [], expand_final: false

  @type t :: %__MODULE__{
          name: String.t(),
          args: [ExHcl.expr()],
          expand_final: boolean()
        }
end

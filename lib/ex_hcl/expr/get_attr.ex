defmodule ExHcl.Expr.GetAttr do
  @moduledoc """
  Represents an attribute access traversal step in HCL2.

  `expr` is the expression node being traversed.
  `key` is the attribute name being accessed.
  """

  @enforce_keys []
  defstruct expr: nil, key: ""

  @type t :: %__MODULE__{
          expr: ExHcl.expr(),
          key: String.t()
        }
end

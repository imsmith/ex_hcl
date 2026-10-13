defmodule ExHcl.Expr.Index do
  @moduledoc """
  Represents an index traversal step in HCL2.

  `expr` is the expression node being indexed.
  `index` is the expression node providing the index key.
  """

  @enforce_keys []
  defstruct expr: nil, index: nil

  @type t :: %__MODULE__{
          expr: ExHcl.expr(),
          index: ExHcl.expr()
        }
end

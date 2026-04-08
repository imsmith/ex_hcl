defmodule ExHcl.Expr.VarAccess do
  @moduledoc """
  Represents a variable or attribute access expression in HCL2.

  `name` is the root identifier (e.g. `"var"`, `"local"`, `"module"`).
  `keys` is the ordered list of subsequent traversal steps
  (e.g. `["name"]` for `var.name`, or `["vpc", "id"]` for
  `module.vpc.id`).
  """

  @enforce_keys []
  defstruct name: nil, keys: []

  @type t :: %__MODULE__{
          name: String.t() | nil,
          keys: [String.t()]
        }
end

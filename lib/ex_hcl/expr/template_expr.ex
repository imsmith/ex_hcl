defmodule ExHcl.Expr.TemplateExpr do
  @moduledoc """
  Represents a template expression in HCL2.

  `parts` is an ordered list of the template's constituent pieces.
  Each part is either a plain `String.t()` literal or an expression
  node for an interpolation (`${}`) or directive (`%{}`) sequence.
  """

  @enforce_keys []
  defstruct parts: []

  @type t :: %__MODULE__{
          parts: [String.t() | ExHcl.expr()]
        }
end

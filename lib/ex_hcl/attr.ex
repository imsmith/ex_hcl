defmodule ExHcl.Attr do
  @moduledoc """
  Represents an HCL2 attribute assignment (name = expr) in a document body.

  The `expr` field holds the evaluated or unevaluated expression value.
  `comments` carries any comments attached to the attribute.  `meta` holds
  parser metadata (source position, etc.).
  """

  @enforce_keys []
  defstruct name: nil, expr: nil, comments: [], meta: %{}

  @type t :: %__MODULE__{
          name: String.t() | nil,
          expr: ExHcl.expr(),
          comments: [ExHcl.Comment.t()],
          meta: map()
        }
end

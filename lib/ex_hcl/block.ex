defmodule ExHcl.Block do
  @moduledoc """
  Represents an HCL2 block element in a document body.

  A block has a `type` (e.g. `"resource"`, `"variable"`), zero or more string
  `labels`, a `body` of nested `Block` and `Attr` nodes, and optional
  `comments` attached to it.  The `meta` map carries any parser metadata
  (source position, etc.) that higher-level stages may attach.
  """

  @enforce_keys []
  defstruct type: nil, labels: [], body: [], comments: [], meta: %{}

  @type t :: %__MODULE__{
          type: String.t() | nil,
          labels: [String.t()],
          body: list(),
          comments: [ExHcl.Comment.t()],
          meta: map()
        }
end

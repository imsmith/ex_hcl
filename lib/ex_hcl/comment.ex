defmodule ExHcl.Comment do
  @moduledoc """
  Represents a comment node in an HCL2 document.

  The `position` field indicates where the comment appears relative to its
  associated node:

    * `:leading`  — one or more lines before the node
    * `:trailing` — on the same line, after the node's closing token
    * `:inline`   — inside a block body, between attributes/blocks
    * `:floating` — not attached to any specific node (e.g. at end of file)
  """

  @enforce_keys []
  defstruct text: nil, position: :leading

  @type position :: :leading | :trailing | :inline | :floating

  @type t :: %__MODULE__{
          text: String.t() | nil,
          position: position()
        }
end

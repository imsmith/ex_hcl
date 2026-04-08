defmodule ExHcl.Document do
  @moduledoc """
  Represents a parsed HCL2 document.

  The `body` field holds the top-level blocks and attributes produced by
  the parser.  All other stages of the pipeline (encoding, walking,
  templating) operate on this struct.
  """

  @enforce_keys []
  defstruct body: []

  @type t :: %__MODULE__{body: list()}
end

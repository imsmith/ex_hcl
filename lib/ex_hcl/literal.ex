defmodule ExHcl.Literal do
  @moduledoc """
  Represents a literal value in an HCL2 expression.

  `value` is the parsed Elixir term (e.g. integer, float, boolean, string).
  `raw` preserves the original source text so round-trip formatting is
  possible without loss of precision or style.
  """

  @enforce_keys []
  defstruct value: nil, raw: nil

  @type t :: %__MODULE__{
          value: term(),
          raw: String.t() | nil
        }
end

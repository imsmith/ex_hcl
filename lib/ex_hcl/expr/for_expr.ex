defmodule ExHcl.Expr.ForExpr do
  @moduledoc """
  Represents a for expression in HCL2.

  `key_var` is the optional key iteration variable name (nil for list for-exprs).
  `val_var` is the value iteration variable name.
  `collection` is the expression node being iterated.
  `value_expr` is the expression node producing each output value.
  `key_expr` is the optional expression node producing each output key
  (present only for object for-exprs).
  `condition` is an optional filter expression node.
  `is_object` distinguishes object for-exprs (`{for ...}`) from
  tuple for-exprs (`[for ...]`).
  """

  @enforce_keys []
  defstruct key_var: nil,
            val_var: "",
            collection: nil,
            value_expr: nil,
            key_expr: nil,
            condition: nil,
            is_object: false

  @type t :: %__MODULE__{
          key_var: String.t() | nil,
          val_var: String.t(),
          collection: ExHcl.expr(),
          value_expr: ExHcl.expr(),
          key_expr: ExHcl.expr() | nil,
          condition: ExHcl.expr() | nil,
          is_object: boolean()
        }
end

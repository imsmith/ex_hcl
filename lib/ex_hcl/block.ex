defmodule ExHcl.Block do
  @moduledoc """
  Represents an HCL2 block element in a document body.

  A block has a `type` (e.g. `"resource"`, `"variable"`), zero or more string
  `labels`, a `body` of nested `Block` and `Attr` nodes, and optional
  `comments` attached to it.  The `meta` map carries any parser metadata
  (source position, etc.) that higher-level stages may attach.

  Implements the `Access` behaviour.  When labels remain, `fetch/2`
  consumes labels one at a time (returning a view with fewer labels).
  Once labels are exhausted, it looks into `body` for blocks and attrs.
  """

  @behaviour Access

  @enforce_keys []
  defstruct type: nil, labels: [], body: [], comments: [], meta: %{}

  @type t :: %__MODULE__{
          type: String.t() | nil,
          labels: [String.t()],
          body: [ExHcl.body_node()],
          comments: [ExHcl.Comment.t()],
          meta: map()
        }

  @impl Access
  def fetch(%__MODULE__{labels: [key | rest]} = block, key) do
    case rest do
      [] -> {:ok, %{block | labels: []}}
      _ -> {:ok, %{block | labels: rest}}
    end
  end

  def fetch(%__MODULE__{labels: [_ | _]}, _key), do: :error

  def fetch(%__MODULE__{labels: [], body: body}, key) do
    find_in_body(body, key)
  end

  @impl Access
  def get_and_update(%__MODULE__{labels: [key | rest]} = block, key, fun) do
    case rest do
      [] ->
        # Last label consumed — pass view with empty labels so body lookups work
        view = %{block | labels: []}
        {current, new_view} = fun.(view)
        {current, %{new_view | labels: block.labels}}

      _ ->
        # Partial label consumption — return view with remaining labels
        view = %{block | labels: rest}
        {current, new_view} = fun.(view)
        {current, %{new_view | labels: [key | new_view.labels]}}
    end
  end

  def get_and_update(%__MODULE__{labels: [_ | _]} = block, _key, fun) do
    {current, _new} = fun.(nil)
    {current, block}
  end

  def get_and_update(%__MODULE__{labels: [], body: body} = block, key, fun) do
    case find_in_body_index(body, key) do
      {:block, idx, child} ->
        {current, new} = fun.(child)
        {current, %{block | body: List.replace_at(body, idx, new)}}

      {:attr, idx, attr} ->
        {current, new} = fun.(attr.expr)
        new_attr = %{attr | expr: new}
        {current, %{block | body: List.replace_at(body, idx, new_attr)}}

      :error ->
        {current, new} = fun.(nil)

        case new do
          :pop -> {current, block}
          value -> {current, %{block | body: body ++ [%ExHcl.Attr{name: key, expr: value}]}}
        end
    end
  end

  @impl Access
  def pop(%__MODULE__{labels: [], body: body} = block, key) do
    case find_in_body_index(body, key) do
      {:block, idx, child} ->
        {child, %{block | body: List.delete_at(body, idx)}}

      {:attr, idx, attr} ->
        {attr.expr, %{block | body: List.delete_at(body, idx)}}

      :error ->
        {nil, block}
    end
  end

  def pop(%__MODULE__{} = block, _key), do: {nil, block}

  defp find_in_body(body, key) do
    case Enum.find(body, &match_key?(&1, key)) do
      %__MODULE__{} = block -> {:ok, block}
      %ExHcl.Attr{expr: expr} -> {:ok, expr}
      nil -> :error
    end
  end

  defp find_in_body_index(body, key) do
    result =
      body
      |> Enum.with_index()
      |> Enum.find_value(fn {elem, idx} ->
        case elem do
          %__MODULE__{} = child when child.type == key -> {:block, idx, child}
          %ExHcl.Attr{name: ^key} = attr -> {:attr, idx, attr}
          _ -> nil
        end
      end)

    result || :error
  end

  defp match_key?(%__MODULE__{type: type}, key), do: type == key
  defp match_key?(%ExHcl.Attr{name: name}, key), do: name == key
  defp match_key?(_, _), do: false
end

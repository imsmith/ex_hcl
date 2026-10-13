defmodule ExHcl.Document do
  @moduledoc """
  Represents a parsed HCL2 document.

  The `body` field holds the top-level blocks and attributes produced by
  the parser.  All other stages of the pipeline (encoding, walking,
  templating) operate on this struct.

  Implements the `Access` behaviour so that `get_in/2`, `put_in/3`, and
  `update_in/3` work naturally on the document tree.

  Also implements `Enumerable`, so `Enum.map/2`, `Enum.filter/2`, etc.
  iterate over top-level body elements.

  ## Examples

      iex> {:ok, doc} = ExHcl.parse("x = 1")
      iex> Enum.count(doc)
      1

      iex> {:ok, doc} = ExHcl.parse(~s(name = "hi"))
      iex> get_in(doc, ["name"]).value
      "hi"

  """

  @behaviour Access

  @enforce_keys []
  defstruct body: []

  @type t :: %__MODULE__{body: [ExHcl.body_node()]}

  @impl Access
  def fetch(%__MODULE__{body: body}, key) do
    find_in_body(body, key)
  end

  @impl Access
  def get_and_update(%__MODULE__{body: body} = doc, key, fun) do
    case find_in_body_index(body, key) do
      {:block, idx, block} ->
        {current, new_block} = fun.(block)
        {current, %{doc | body: List.replace_at(body, idx, new_block)}}

      {:attr, idx, attr} ->
        {current, new_val} = fun.(attr.expr)
        {current, %{doc | body: List.replace_at(body, idx, %{attr | expr: new_val})}}

      :error ->
        {current, new_val} = fun.(nil)

        if new_val == :pop do
          {current, doc}
        else
          {current, %{doc | body: body ++ [%ExHcl.Attr{name: key, expr: new_val}]}}
        end
    end
  end

  @impl Access
  def pop(%__MODULE__{body: body} = doc, key) do
    case find_in_body_index(body, key) do
      {:block, idx, block} ->
        {block, %{doc | body: List.delete_at(body, idx)}}

      {:attr, idx, attr} ->
        {attr.expr, %{doc | body: List.delete_at(body, idx)}}

      :error ->
        {nil, doc}
    end
  end

  defp find_in_body(body, key) do
    case Enum.find(body, &match_key?(&1, key)) do
      %ExHcl.Block{} = block -> {:ok, block}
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
          %ExHcl.Block{} = block when block.type == key -> {:block, idx, block}
          %ExHcl.Attr{name: ^key} = attr -> {:attr, idx, attr}
          _ -> nil
        end
      end)

    result || :error
  end

  defp match_key?(%ExHcl.Block{type: type}, key), do: type == key
  defp match_key?(%ExHcl.Attr{name: name}, key), do: name == key
  defp match_key?(_, _), do: false
end

defimpl Enumerable, for: ExHcl.Document do
  def count(%ExHcl.Document{body: body}), do: {:ok, length(body)}

  def member?(%ExHcl.Document{body: body}, element), do: {:ok, Enum.member?(body, element)}

  def slice(%ExHcl.Document{body: body}) do
    size = length(body)
    {:ok, size, fn start, len, _step -> Enum.slice(body, start, len) end}
  end

  def reduce(%ExHcl.Document{body: body}, acc, fun) do
    Enumerable.List.reduce(body, acc, fun)
  end
end

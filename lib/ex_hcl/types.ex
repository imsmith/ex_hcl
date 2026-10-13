defmodule ExHcl.Types do
  @moduledoc """
  Type registry for value validation.

  Ships with built-in HCL primitive types and allows applications to register
  custom domain types (e.g. `:cidr`, `:arn`) with arbitrary validator functions.

  Validators may return `true`/`false` or `:ok`/`{:error, reason}`.

  ## Usage

      # Start the registry (or add to your supervision tree)
      ExHcl.Types.start_link([])

      # Validate against a built-in type
      :ok = ExHcl.Types.validate(:string, "hello")

      # Register a custom type
      ExHcl.Types.register(:cidr, fn v ->
        is_binary(v) and Regex.match?(~r/^\\d+\\.\\d+\\.\\d+\\.\\d+\\/\\d+$/, v)
      end)

      :ok = ExHcl.Types.validate(:cidr, "10.0.0.0/8")
  """

  use Agent

  @doc "Start the type registry Agent."
  @spec start_link(term()) :: Agent.on_start()
  def start_link(_opts), do: Agent.start_link(&builtin_types/0, name: __MODULE__)

  defp builtin_types do
    %{
      string: fn v -> is_binary(v) end,
      number: fn v -> is_integer(v) or is_float(v) end,
      bool: fn v -> is_boolean(v) end,
      list: fn v -> is_list(v) end,
      map: fn v -> is_map(v) end,
      any: fn _ -> true end
    }
  end

  @doc """
  Register a custom type with a validator function.

  The validator receives a single value and must return `true`/`false` or
  `:ok`/`{:error, reason}`. Registering an existing name overwrites it.
  """
  @spec register(atom(), (term() -> boolean() | :ok | {:error, term()})) :: :ok
  def register(type_name, validator) when is_atom(type_name) and is_function(validator, 1) do
    Agent.update(__MODULE__, &Map.put(&1, type_name, validator))
  end

  @doc """
  Remove a registered type.  Built-in types can be removed too.
  """
  @spec unregister(atom()) :: :ok
  def unregister(type_name) when is_atom(type_name) do
    Agent.update(__MODULE__, &Map.delete(&1, type_name))
  end

  @doc """
  Reset the registry to built-in types only, removing all custom registrations.
  """
  @spec reset() :: :ok
  def reset do
    Agent.update(__MODULE__, fn _ -> builtin_types() end)
  end

  @doc """
  Validate a value against a registered type.

  Returns `:ok` on success, `{:error, reason}` on failure or unknown type.

  ## Examples

      iex> ExHcl.Types.start_link([])
      iex> ExHcl.Types.validate(:string, "hello")
      :ok
      iex> ExHcl.Types.validate(:number, "hello")
      {:error, "value does not match type number"}
      iex> ExHcl.Types.validate(:nope, 1)
      {:error, "unknown type: nope"}

  """
  @spec validate(atom(), term()) :: :ok | {:error, term()}
  def validate(type_name, value) do
    case Agent.get(__MODULE__, &Map.get(&1, type_name)) do
      nil ->
        {:error, "unknown type: #{type_name}"}

      validator ->
        case validator.(value) do
          true -> :ok
          false -> {:error, "value does not match type #{type_name}"}
          :ok -> :ok
          {:error, _} = err -> err
        end
    end
  end
end

defmodule ExHcl.TypespecTest do
  @moduledoc """
  Elixir 1.20's type checker infers types and never reads `@spec`, so spec
  coverage of the public API is enforced here rather than by the compiler.
  """
  use ExUnit.Case, async: true

  @skip [:child_spec, :module_info]

  test "every public function in :ex_hcl has a @spec" do
    {:ok, modules} = :application.get_key(:ex_hcl, :modules)

    missing =
      for mod <- modules,
          Code.ensure_loaded!(mod),
          not function_exported?(mod, :__impl__, 1),
          specs = spec_arities(mod),
          callbacks = callback_set(mod),
          {fun, arity} <- mod.module_info(:exports),
          fun not in @skip,
          not String.starts_with?(Atom.to_string(fun), "__"),
          {fun, arity} not in callbacks,
          not covered?(specs, fun, arity),
          do: {mod, fun, arity}

    assert missing == []
  end

  defp spec_arities(mod) do
    {:ok, specs} = Code.Typespec.fetch_specs(mod)
    Enum.map(specs, fn {{fun, arity}, _} -> {fun, arity} end)
  end

  # A spec on the full arity also documents the default-argument arities.
  defp covered?(specs, fun, arity) do
    Enum.any?(specs, fn {f, a} -> f == fun and a >= arity end)
  end

  defp callback_set(mod) do
    mod.module_info(:attributes)
    |> Keyword.get_values(:behaviour)
    |> List.flatten()
    |> Enum.flat_map(& &1.behaviour_info(:callbacks))
    |> MapSet.new()
  end
end

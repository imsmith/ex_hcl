defmodule ExHcl.Functions do
  @moduledoc """
  Curated registry of functions available during HCL expression evaluation.

  Ships with the standard HCL built-in functions.  Applications may register
  additional functions via `register/2`, but only through this module — the
  decoder never accepts arbitrary function references.

  All registered functions must be pure data transformations.  The registry
  validates arity at registration time.

  ## Built-in functions

  String: `upper`, `lower`, `trim`, `trimspace`, `replace`, `substr`,
  `join`, `split`, `format`, `chomp`, `indent`, `title`, `regex_replace`

  Numeric: `abs`, `ceil`, `floor`, `log`, `pow`, `signum`, `min`, `max`,
  `parseint`

  Collection: `length`, `keys`, `values`, `lookup`, `merge`, `concat`,
  `flatten`, `distinct`, `sort`, `reverse`, `contains`, `index`,
  `element`, `slice`, `chunklist`, `zipmap`, `coalesce`, `compact`,
  `toset`, `tolist`, `tomap`

  Type: `tostring`, `tonumber`, `tobool`, `type`, `can`, `try`

  Encoding: `jsonencode`, `jsondecode`, `base64encode`, `base64decode`,
  `urlencode`

  ## Examples

      ExHcl.Functions.call("upper", ["hello"])
      #=> {:ok, "HELLO"}

      ExHcl.Functions.call("length", [[1, 2, 3]])
      #=> {:ok, 3}

      ExHcl.Functions.call("unknown_fn", [])
      #=> {:error, {:unknown_function, "unknown_fn"}}

  """

  use Agent

  @doc """
  Start the function registry with built-in HCL functions.
  """
  @spec start_link(term()) :: Agent.on_start()
  def start_link(_opts) do
    Agent.start_link(&builtin_functions/0, name: __MODULE__)
  end

  @doc """
  Register a named function with a specific arity.

  The function must be a captured function reference.  Arity is validated
  at registration time.

  ## Examples

      ExHcl.Functions.register("double", {&(&1 * 2), 1})

  """
  @spec register(String.t(), {function(), non_neg_integer()}) :: :ok | {:error, term()}
  def register(name, {func, arity})
      when is_binary(name) and is_function(func) and is_integer(arity) and arity >= 0 do
    if :erlang.fun_info(func)[:arity] == arity do
      Agent.update(__MODULE__, &Map.put(&1, name, {func, arity}))
    else
      {:error, {:arity_mismatch, name, arity, :erlang.fun_info(func)[:arity]}}
    end
  end

  def register(name, _) when is_binary(name) do
    {:error, {:invalid_registration, name, "expected {function, arity} tuple"}}
  end

  @doc """
  Call a registered function by name with the given arguments.

  Returns `{:ok, result}` on success, or `{:error, reason}` if the function
  is unknown or arity mismatches.

  ## Examples

      iex> ExHcl.Functions.start_link([])
      iex> ExHcl.Functions.call("upper", ["hello"])
      {:ok, "HELLO"}
      iex> ExHcl.Functions.call("length", [[1, 2, 3]])
      {:ok, 3}
      iex> ExHcl.Functions.call("nonexistent", [])
      {:error, {:unknown_function, "nonexistent"}}

  """
  @spec call(String.t(), [term()]) :: {:ok, term()} | {:error, term()}
  def call(name, args) when is_binary(name) and is_list(args) do
    case lookup(name) do
      {:ok, {func, arity}} ->
        if length(args) == arity do
          try do
            {:ok, apply(func, args)}
          rescue
            e in [
              ArgumentError,
              ArithmeticError,
              FunctionClauseError,
              MatchError,
              BadMapError,
              Regex.CompileError,
              ErlangError
            ] ->
              {:error, {:function_error, name, Exception.message(e)}}
          end
        else
          {:error, {:arity_mismatch, name, arity, length(args)}}
        end

      :error ->
        {:error, {:unknown_function, name}}
    end
  end

  @doc """
  Look up a registered function by name.

  Returns `{:ok, {func, arity}}` or `:error`.

  ## Examples

      iex> ExHcl.Functions.start_link([])
      iex> {:ok, {_func, arity}} = ExHcl.Functions.lookup("upper")
      iex> arity
      1
      iex> ExHcl.Functions.lookup("nonexistent")
      :error

  """
  @spec lookup(String.t()) :: {:ok, {function(), non_neg_integer()}} | :error
  def lookup(name) when is_binary(name) do
    case Agent.get(__MODULE__, &Map.get(&1, name)) do
      nil -> :error
      entry -> {:ok, entry}
    end
  end

  @doc """
  List all registered function names, sorted alphabetically.

  """
  @spec list() :: [String.t()]
  def list do
    Agent.get(__MODULE__, &Map.keys/1) |> Enum.sort()
  end

  @doc """
  Remove a registered function.
  """
  @spec unregister(String.t()) :: :ok
  def unregister(name) when is_binary(name) do
    Agent.update(__MODULE__, &Map.delete(&1, name))
  end

  @doc """
  Reset the registry to built-in functions only.
  """
  @spec reset() :: :ok
  def reset do
    Agent.update(__MODULE__, fn _ -> builtin_functions() end)
  end

  # --- Built-in function definitions ---

  defp builtin_functions do
    %{}
    |> register_string_functions()
    |> register_numeric_functions()
    |> register_collection_functions()
    |> register_type_functions()
    |> register_encoding_functions()
  end

  defp register_string_functions(fns) do
    fns
    |> Map.put("upper", {&String.upcase/1, 1})
    |> Map.put("lower", {&String.downcase/1, 1})
    |> Map.put("trim", {&String.trim/1, 1})
    |> Map.put("trimspace", {&String.trim/1, 1})
    |> Map.put("chomp", {&hcl_chomp/1, 1})
    |> Map.put("title", {&string_title/1, 1})
    |> Map.put("replace", {&String.replace/3, 3})
    |> Map.put("substr", {&hcl_substr/3, 3})
    |> Map.put("join", {&Enum.join/2, 2})
    |> Map.put("split", {&hcl_split/2, 2})
    |> Map.put("format", {&hcl_format/2, 2})
    |> Map.put("indent", {&hcl_indent/2, 2})
    |> Map.put("regex_replace", {&hcl_regex_replace/3, 3})
  end

  defp register_numeric_functions(fns) do
    fns
    |> Map.put("abs", {&Kernel.abs/1, 1})
    |> Map.put("ceil", {&hcl_ceil/1, 1})
    |> Map.put("floor", {&hcl_floor/1, 1})
    |> Map.put("log", {&:math.log/1, 1})
    |> Map.put("pow", {&:math.pow/2, 2})
    |> Map.put("signum", {&hcl_signum/1, 1})
    |> Map.put("min", {&Enum.min/1, 1})
    |> Map.put("max", {&Enum.max/1, 1})
    |> Map.put("parseint", {&hcl_parseint/2, 2})
  end

  defp register_collection_functions(fns) do
    fns
    |> Map.put("length", {&hcl_length/1, 1})
    |> Map.put("keys", {&Map.keys/1, 1})
    |> Map.put("values", {&Map.values/1, 1})
    |> Map.put("lookup", {&hcl_lookup/3, 3})
    |> Map.put("merge", {&Map.merge/2, 2})
    |> Map.put("concat", {&hcl_concat/1, 1})
    |> Map.put("flatten", {&List.flatten/1, 1})
    |> Map.put("distinct", {&Enum.uniq/1, 1})
    |> Map.put("sort", {&Enum.sort/1, 1})
    |> Map.put("reverse", {&Enum.reverse/1, 1})
    |> Map.put("contains", {&Enum.member?/2, 2})
    |> Map.put("index", {&hcl_index/2, 2})
    |> Map.put("element", {&Enum.at/2, 2})
    |> Map.put("slice", {&Enum.slice/3, 3})
    |> Map.put("chunklist", {&Enum.chunk_every/2, 2})
    |> Map.put("zipmap", {&hcl_zipmap/2, 2})
    |> Map.put("coalesce", {&hcl_coalesce/1, 1})
    |> Map.put("compact", {&hcl_compact/1, 1})
    |> Map.put("toset", {&MapSet.new/1, 1})
    |> Map.put("tolist", {&Enum.to_list/1, 1})
    |> Map.put("tomap", {&Map.new/1, 1})
  end

  defp register_type_functions(fns) do
    fns
    |> Map.put("tostring", {&to_string/1, 1})
    |> Map.put("tonumber", {&hcl_tonumber/1, 1})
    |> Map.put("tobool", {&hcl_tobool/1, 1})
    |> Map.put("type", {&hcl_type/1, 1})

    # "can" and "try" are omitted — they execute arbitrary expressions,
    # which conflicts with the safe function registry design.
  end

  defp register_encoding_functions(fns) do
    fns
    |> Map.put("jsonencode", {&Jason.encode!/1, 1})
    |> Map.put("jsondecode", {&hcl_jsondecode/1, 1})
    |> Map.put("base64encode", {&Base.encode64/1, 1})
    |> Map.put("base64decode", {&Base.decode64!/1, 1})
    |> Map.put("urlencode", {&URI.encode/1, 1})
  end

  # --- Implementation functions ---

  defp hcl_chomp(str), do: String.trim_trailing(str, "\n")

  defp hcl_split(str, sep), do: String.split(str, sep)

  defp hcl_ceil(n), do: n |> Float.ceil() |> trunc()

  defp hcl_floor(n), do: n |> Float.floor() |> trunc()

  defp hcl_compact(list), do: Enum.reject(list, &is_nil/1)

  defp string_title(str) do
    str
    |> String.split(~r/[\s_-]+/)
    |> Enum.map_join(" ", fn word ->
      case String.split_at(word, 1) do
        {first, rest} -> String.upcase(first) <> rest
      end
    end)
  end

  defp hcl_substr(str, offset, length) do
    String.slice(str, offset, length)
  end

  @max_format_len 4_096

  defp hcl_format(format_str, args) when is_list(args) do
    if byte_size(format_str) > @max_format_len do
      raise ArgumentError, "format string exceeds #{@max_format_len} bytes"
    end

    :io_lib.format(String.to_charlist(format_str), args) |> IO.iodata_to_binary()
  end

  @max_indent 1_000

  defp hcl_indent(spaces, str) when is_integer(spaces) and is_binary(str) do
    if spaces < 0 or spaces > @max_indent do
      raise ArgumentError, "indent spaces must be between 0 and #{@max_indent}"
    end

    pad = String.duplicate(" ", spaces)

    str
    |> String.split("\n")
    |> Enum.map_join("\n", fn line ->
      if line == "", do: "", else: pad <> line
    end)
  end

  @regex_timeout_ms 5_000

  defp hcl_regex_replace(str, pattern, replacement) do
    task = Task.async(fn -> Regex.replace(Regex.compile!(pattern), str, replacement) end)

    case Task.yield(task, @regex_timeout_ms) || Task.shutdown(task, :brutal_kill) do
      {:ok, result} -> result
      nil -> raise ArgumentError, "regex_replace timed out (possible ReDoS pattern)"
    end
  end

  defp hcl_signum(n) when n > 0, do: 1
  defp hcl_signum(n) when n < 0, do: -1
  defp hcl_signum(_), do: 0

  defp hcl_parseint(str, base) do
    {n, ""} = Integer.parse(str, base)
    n
  end

  defp hcl_length(v) when is_list(v), do: length(v)
  defp hcl_length(v) when is_map(v), do: map_size(v)
  defp hcl_length(v) when is_binary(v), do: String.length(v)

  defp hcl_lookup(map, key, default) do
    Map.get(map, key, default)
  end

  defp hcl_concat(lists) when is_list(lists) do
    List.flatten(lists, [])
  end

  defp hcl_index(list, value) when is_list(list) do
    Enum.find_index(list, &(&1 == value))
  end

  defp hcl_zipmap(keys, values) do
    Enum.zip(keys, values) |> Map.new()
  end

  defp hcl_coalesce(list) when is_list(list) do
    Enum.find(list, &(&1 != nil and &1 != ""))
  end

  defp hcl_tonumber(v) when is_number(v), do: v

  defp hcl_tonumber(v) when is_binary(v) do
    case Integer.parse(v) do
      {n, ""} ->
        n

      _ ->
        case Float.parse(v) do
          {f, ""} -> f
          _ -> raise ArgumentError, "cannot convert #{inspect(v)} to number"
        end
    end
  end

  defp hcl_tobool(true), do: true
  defp hcl_tobool(false), do: false
  defp hcl_tobool("true"), do: true
  defp hcl_tobool("false"), do: false

  @max_json_decode_bytes ExHcl.Limits.max_input_bytes()

  defp hcl_jsondecode(str) when is_binary(str) do
    if byte_size(str) > @max_json_decode_bytes do
      raise ArgumentError, "jsondecode input exceeds #{@max_json_decode_bytes} bytes"
    end

    Jason.decode!(str)
  end

  defp hcl_type(v) when is_binary(v), do: "string"
  defp hcl_type(v) when is_integer(v), do: "number"
  defp hcl_type(v) when is_float(v), do: "number"
  defp hcl_type(v) when is_boolean(v), do: "bool"
  defp hcl_type(v) when is_list(v), do: "list"
  defp hcl_type(v) when is_map(v), do: "map"
  defp hcl_type(nil), do: "null"
  defp hcl_type(_), do: "unknown"
end

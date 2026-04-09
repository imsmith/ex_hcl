defmodule ExHcl.Json do
  @moduledoc """
  Parses HCL JSON syntax into the same `%Document{}` tree as the native
  HCL parser.

  HCL can be represented as JSON where strings containing `${}` are
  evaluated as template expressions.  Nested objects whose values are all
  objects are treated as block nesting (type -> labels -> body).
  """

  alias ExHcl.{Attr, Block, Document, Literal}
  alias ExHcl.Expr.TemplateExpr
  alias ExHcl.Parser.Grammar

  @doc """
  Parse a JSON string into a `%Document{}`.

  Returns `{:ok, document}` or `{:error, reason}`.
  """
  @spec parse(String.t()) :: {:ok, Document.t()} | {:error, term()}
  def parse(json_string) do
    case Jason.decode(json_string) do
      {:ok, root} when is_map(root) ->
        body = convert_body(root)
        {:ok, %Document{body: body}}

      {:ok, _} ->
        {:error, :root_must_be_object}

      {:error, %Jason.DecodeError{} = err} ->
        {:error, {:json_decode_error, Exception.message(err)}}
    end
  end

  # Convert a map into a list of body nodes (Attrs and Blocks).
  # Keys whose values are objects that follow HCL block nesting convention
  # become Blocks; everything else becomes Attrs.
  defp convert_body(map) when is_map(map) do
    Enum.map(map, fn {key, value} ->
      case value do
        nested when is_map(nested) and map_size(nested) > 0 ->
          if all_values_objects?(nested) do
            # Block nesting: drill down collecting labels
            build_blocks(key, nested)
          else
            # Mixed values — treat as a block with attrs in body
            %Block{
              type: key,
              labels: [],
              body: convert_body(nested)
            }
          end

        _ ->
          %Attr{name: key, expr: convert_value(value)}
      end
    end)
    |> List.flatten()
  end

  # Build blocks by consuming layers of single-key objects as labels.
  # {"resource": {"aws_instance": {"web": {attrs...}}}}
  # → Block type="resource", labels=["aws_instance", "web"], body=[attrs]
  defp build_blocks(type, nested_map) do
    Enum.map(nested_map, fn {label, value} ->
      case value do
        inner when is_map(inner) and map_size(inner) > 0 ->
          if all_values_objects?(inner) do
            # Another layer of labels
            Enum.map(inner, fn {sub_label, sub_value} ->
              {labels, body_map} = collect_labels([label, sub_label], sub_value)

              %Block{
                type: type,
                labels: labels,
                body: convert_body(body_map)
              }
            end)
          else
            # Reached the body
            %Block{
              type: type,
              labels: [label],
              body: convert_body(inner)
            }
          end

        inner when is_map(inner) ->
          %Block{type: type, labels: [label], body: []}

        _ ->
          # Shouldn't happen since we checked all_values_objects?, but handle gracefully
          %Attr{name: type, expr: convert_value(%{label => value})}
      end
    end)
    |> List.flatten()
  end

  # Continue collecting labels through nested all-object maps
  defp collect_labels(labels_so_far, value) when is_map(value) do
    if map_size(value) > 0 and all_values_objects?(value) do
      # More nesting — but we only continue if there's exactly one key
      # (otherwise we've reached the body level with multiple blocks)
      if map_size(value) == 1 do
        [{next_label, next_value}] = Map.to_list(value)
        collect_labels(labels_so_far ++ [next_label], next_value)
      else
        {labels_so_far, value}
      end
    else
      {labels_so_far, value}
    end
  end

  defp collect_labels(labels_so_far, value), do: {labels_so_far, value}

  defp all_values_objects?(map) when is_map(map) do
    Enum.all?(map, fn {_k, v} -> is_map(v) end)
  end

  # Convert a JSON value to an HCL expression node
  defp convert_value(value) when is_binary(value) do
    if String.contains?(value, "${") do
      case Grammar.parse_template(value) do
        {:ok, parts} -> %TemplateExpr{parts: parts}
        {:error, _} -> %Literal{value: value, raw: inspect(value)}
      end
    else
      %Literal{value: value, raw: inspect(value)}
    end
  end

  defp convert_value(value) when is_integer(value) do
    %Literal{value: value, raw: Integer.to_string(value)}
  end

  defp convert_value(value) when is_float(value) do
    %Literal{value: value, raw: Float.to_string(value)}
  end

  defp convert_value(value) when is_boolean(value) do
    %Literal{value: value, raw: to_string(value)}
  end

  defp convert_value(nil) do
    %Literal{value: nil, raw: "null"}
  end

  defp convert_value(value) when is_list(value) do
    items = Enum.map(value, &convert_value/1)
    %Literal{value: items}
  end

  defp convert_value(value) when is_map(value) do
    # Nested object as a value (not block nesting) — convert to map of attrs
    pairs =
      Enum.map(value, fn {k, v} ->
        {k, convert_value(v)}
      end)
      |> Map.new()

    %Literal{value: pairs}
  end
end

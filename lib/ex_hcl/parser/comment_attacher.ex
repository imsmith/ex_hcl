defmodule ExHcl.Parser.CommentAttacher do
  @moduledoc """
  Post-parse step that attaches comments to their owning nodes in the
  document tree.

  ## Attachment Rules

    * A line comment (`#` or `//`) or block comment (`/* */`) attaches as
      `:leading` to the next node on the nearest subsequent line.
    * An inline comment (same line as an attribute or block header) attaches
      as `:inline` to that node.
    * A blank line between a comment and the next node breaks attachment —
      the comment becomes `:floating` on the parent body.
  """

  alias ExHcl.{Block, Attr, Comment}

  @doc """
  Walk the document tree and assign each comment to the appropriate node.

  `comments` is a list of `{line, text}` tuples.
  `blank_lines` is a `MapSet` of line numbers that are blank.
  """
  @spec attach([ExHcl.body_node()], [{pos_integer(), String.t()}], MapSet.t(pos_integer())) ::
          [ExHcl.body_node()]
  def attach(body, comments, blank_lines) do
    comments = Enum.sort_by(comments, fn {line, _} -> line end)
    attach_body(body, comments, blank_lines)
  end

  # ---------------------------------------------------------------------------
  # Body-level attachment
  # ---------------------------------------------------------------------------

  defp attach_body(body, [], _blank_lines), do: body

  defp attach_body(body, comments, blank_lines) do
    # First, separate comments that belong inside child blocks from
    # comments that belong to this body level.
    {own_comments, body} = scope_and_recurse(body, comments, blank_lines)

    # Now process only own_comments against this body's direct nodes
    process_comments(body, own_comments, blank_lines)
  end

  # Partition comments: those inside a block's body go to the block,
  # the rest stay at this level.
  defp scope_and_recurse(body, comments, blank_lines) do
    # For each block, determine its line range and claim comments inside it
    {body, remaining_comments} =
      Enum.map_reduce(body, comments, fn
        %Block{} = block, remaining ->
          block_start = node_line(block)
          block_end = block_end_line(block, blank_lines)

          {inner, outer} =
            Enum.split_with(remaining, fn {line, _} ->
              line > block_start and line <= block_end
            end)

          updated_block =
            if inner == [] do
              block
            else
              %{block | body: attach_body(block.body, inner, blank_lines)}
            end

          {updated_block, outer}

        node, remaining ->
          {node, remaining}
      end)

    {remaining_comments, body}
  end

  # Process comments that belong to this body level
  defp process_comments(body, [], _blank_lines), do: body

  defp process_comments(body, comments, blank_lines) do
    node_lines = Enum.map(body, fn node -> {node, node_line(node)} end)

    # Partition into inline (same line as a node) and others
    {inline_comments, other_comments} =
      Enum.split_with(comments, fn {line, _text} ->
        Enum.any?(node_lines, fn {_node, nl} -> nl == line end)
      end)

    # Attach inline comments
    body =
      Enum.map(body, fn node ->
        nl = node_line(node)

        matching =
          inline_comments
          |> Enum.filter(fn {line, _} -> line == nl end)
          |> Enum.map(fn {_line, text} -> %Comment{text: text, position: :inline} end)

        if matching == [] do
          node
        else
          update_comments(node, node_comments(node) ++ matching)
        end
      end)

    # For non-inline comments, determine leading vs floating
    {body, floating} =
      Enum.reduce(other_comments, {body, []}, fn {comment_line, text}, {body_acc, float_acc} ->
        next_node_info =
          node_lines
          |> Enum.filter(fn {_node, nl} -> nl != nil and nl > comment_line end)
          |> Enum.sort_by(fn {_node, nl} -> nl end)
          |> List.first()

        case next_node_info do
          nil ->
            {body_acc, float_acc ++ [%Comment{text: text, position: :floating}]}

          {_next_node, next_line} ->
            if blank_line_between?(comment_line, next_line, blank_lines) do
              {body_acc, float_acc ++ [%Comment{text: text, position: :floating}]}
            else
              body_acc =
                Enum.map(body_acc, fn node ->
                  if node_line(node) == next_line do
                    comment_struct = %Comment{text: text, position: :leading}
                    update_comments(node, [comment_struct | node_comments(node)])
                  else
                    node
                  end
                end)

              {body_acc, float_acc}
            end
        end
      end)

    # Insert floating comments into the body
    body ++ floating
  end

  # ---------------------------------------------------------------------------
  # Helpers
  # ---------------------------------------------------------------------------

  defp node_line(%Attr{meta: %{line: line}}), do: line
  defp node_line(%Block{meta: %{line: line}}), do: line
  defp node_line(%Comment{}), do: nil
  defp node_line(_), do: nil

  defp node_comments(%Attr{comments: c}), do: c
  defp node_comments(%Block{comments: c}), do: c

  defp update_comments(%Attr{} = node, comments), do: %{node | comments: comments}
  defp update_comments(%Block{} = node, comments), do: %{node | comments: comments}

  # Estimate block end line: max line of body nodes, plus a margin
  # for the closing brace.
  defp block_end_line(%Block{body: [], meta: %{line: line}}, _blank_lines) do
    # Empty block: assume closing brace is on same or next line
    line + 1
  end

  defp block_end_line(%Block{body: body}, _blank_lines) do
    max_line =
      body
      |> Enum.map(&node_line/1)
      |> Enum.reject(&is_nil/1)
      |> case do
        [] -> 0
        lines -> Enum.max(lines)
      end

    # Add 1 to account for closing brace line
    max_line + 1
  end

  defp blank_line_between?(comment_line, node_line, _blank_lines)
       when node_line <= comment_line + 1 do
    false
  end

  defp blank_line_between?(comment_line, node_line, blank_lines) do
    (comment_line + 1)..(node_line - 1)
    |> Enum.any?(fn line -> MapSet.member?(blank_lines, line) end)
  end
end

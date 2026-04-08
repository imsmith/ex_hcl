defmodule ExHclTest do
  @moduledoc false
  use ExUnit.Case, async: true

  describe "parse/2" do
    test "returns {:error, :not_implemented} for empty input" do
      assert ExHcl.parse("") == {:error, :not_implemented}
    end
  end
end

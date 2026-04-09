defmodule ExHcl.TypesTest do
  @moduledoc false

  use ExUnit.Case, async: true

  setup do
    start_supervised!(ExHcl.Types)
    :ok
  end

  describe "built-in types — valid values" do
    test "string accepts a binary" do
      assert :ok = ExHcl.Types.validate(:string, "hello")
    end

    test "number accepts an integer" do
      assert :ok = ExHcl.Types.validate(:number, 42)
    end

    test "number accepts a float" do
      assert :ok = ExHcl.Types.validate(:number, 3.14)
    end

    test "bool accepts true" do
      assert :ok = ExHcl.Types.validate(:bool, true)
    end

    test "bool accepts false" do
      assert :ok = ExHcl.Types.validate(:bool, false)
    end

    test "list accepts a list" do
      assert :ok = ExHcl.Types.validate(:list, [1, 2, 3])
    end

    test "list accepts an empty list" do
      assert :ok = ExHcl.Types.validate(:list, [])
    end

    test "map accepts a map" do
      assert :ok = ExHcl.Types.validate(:map, %{key: "value"})
    end

    test "any accepts any value" do
      assert :ok = ExHcl.Types.validate(:any, "string")
      assert :ok = ExHcl.Types.validate(:any, 42)
      assert :ok = ExHcl.Types.validate(:any, nil)
    end
  end

  describe "built-in types — invalid values" do
    test "string rejects a non-binary" do
      assert {:error, _} = ExHcl.Types.validate(:string, 123)
    end

    test "number rejects a string" do
      assert {:error, _} = ExHcl.Types.validate(:number, "42")
    end

    test "bool rejects a non-boolean" do
      assert {:error, _} = ExHcl.Types.validate(:bool, 1)
    end

    test "list rejects a map" do
      assert {:error, _} = ExHcl.Types.validate(:list, %{})
    end

    test "map rejects a list" do
      assert {:error, _} = ExHcl.Types.validate(:map, [])
    end
  end

  describe "custom types" do
    test "register and validate a CIDR type" do
      cidr_validator = fn v ->
        is_binary(v) and Regex.match?(~r/^\d+\.\d+\.\d+\.\d+\/\d+$/, v)
      end

      ExHcl.Types.register(:cidr, cidr_validator)

      assert :ok = ExHcl.Types.validate(:cidr, "10.0.0.0/8")
      assert :ok = ExHcl.Types.validate(:cidr, "192.168.1.0/24")
    end

    test "custom CIDR type rejects invalid values" do
      ExHcl.Types.register(:cidr, fn v ->
        is_binary(v) and Regex.match?(~r/^\d+\.\d+\.\d+\.\d+\/\d+$/, v)
      end)

      assert {:error, _} = ExHcl.Types.validate(:cidr, "not-a-cidr")
      assert {:error, _} = ExHcl.Types.validate(:cidr, 42)
    end

    test "validator returning :ok/{:error, msg} is respected" do
      ExHcl.Types.register(:positive, fn v ->
        if is_integer(v) and v > 0, do: :ok, else: {:error, "must be a positive integer"}
      end)

      assert :ok = ExHcl.Types.validate(:positive, 5)
      assert {:error, "must be a positive integer"} = ExHcl.Types.validate(:positive, -1)
      assert {:error, "must be a positive integer"} = ExHcl.Types.validate(:positive, "foo")
    end

    test "registering overwrites an existing type" do
      # First registration: always false
      ExHcl.Types.register(:overwritten, fn _ -> false end)
      assert {:error, _} = ExHcl.Types.validate(:overwritten, "anything")

      # Overwrite: always true
      ExHcl.Types.register(:overwritten, fn _ -> true end)
      assert :ok = ExHcl.Types.validate(:overwritten, "anything")
    end
  end

  describe "unknown type" do
    test "returns error for unregistered type" do
      assert {:error, "unknown type: nonexistent"} =
               ExHcl.Types.validate(:nonexistent, "value")
    end
  end

  describe "unregister/1" do
    test "removes a custom type" do
      ExHcl.Types.register(:temp, fn _ -> true end)
      assert :ok = ExHcl.Types.validate(:temp, "x")

      ExHcl.Types.unregister(:temp)
      assert {:error, _} = ExHcl.Types.validate(:temp, "x")
    end

    test "can remove a built-in type" do
      assert :ok = ExHcl.Types.validate(:string, "hi")

      ExHcl.Types.unregister(:string)
      assert {:error, _} = ExHcl.Types.validate(:string, "hi")
    end
  end

  describe "reset/0" do
    test "restores built-in types after custom registrations" do
      ExHcl.Types.register(:custom, fn _ -> true end)
      assert :ok = ExHcl.Types.validate(:custom, "x")

      ExHcl.Types.reset()
      assert {:error, _} = ExHcl.Types.validate(:custom, "x")
      # Built-ins still work
      assert :ok = ExHcl.Types.validate(:string, "hi")
    end

    test "restores built-in types after removal" do
      ExHcl.Types.unregister(:string)
      assert {:error, _} = ExHcl.Types.validate(:string, "hi")

      ExHcl.Types.reset()
      assert :ok = ExHcl.Types.validate(:string, "hi")
    end
  end
end

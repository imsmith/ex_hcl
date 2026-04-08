defmodule ExHcl do
  @moduledoc """
  HCL2 parser, encoder, and manipulation library for Elixir.

  All public functions in this module form the primary API surface.  At this
  stage every function returns `{:error, :not_implemented}` — implementations
  are added incrementally in subsequent tasks.
  """

  alias ExHcl.Document

  @type parse_opt :: {:filename, String.t()}
  @type encode_opt :: {:indent, non_neg_integer()}

  @doc """
  Parse HCL2 source text into an `ExHcl.Document`.

  ## Options

  - `:filename` — used only in error messages; defaults to `"<input>"`.
  """
  @spec parse(String.t(), [parse_opt()]) :: {:ok, Document.t()} | {:error, term()}
  def parse(_source, _opts \\ []), do: {:error, :not_implemented}

  @doc """
  Decode (parse + validate) HCL2 source text into an `ExHcl.Document`.
  """
  @spec decode(String.t(), [parse_opt()]) :: {:ok, Document.t()} | {:error, term()}
  def decode(_source, _opts \\ []), do: {:error, :not_implemented}

  @doc """
  Encode an `ExHcl.Document` to an HCL2 string.
  """
  @spec encode(Document.t()) :: {:ok, String.t()} | {:error, term()}
  def encode(_document), do: {:error, :not_implemented}

  @doc """
  Encode an `ExHcl.Document` to an iodata representation.
  """
  @spec encode_to_iodata(Document.t()) :: {:ok, iodata()} | {:error, term()}
  def encode_to_iodata(_document), do: {:error, :not_implemented}

  @doc """
  Walk every node in an `ExHcl.Document`, calling `fun` on each.
  """
  @spec walk(Document.t(), (term() -> term())) :: {:ok, Document.t()} | {:error, term()}
  def walk(_document, _fun), do: {:error, :not_implemented}

  @doc """
  Convert an `ExHcl.Document` to a template representation.
  """
  @spec to_template(Document.t()) :: {:ok, term()} | {:error, term()}
  def to_template(_document), do: {:error, :not_implemented}

  @doc """
  Fill template variables in an `ExHcl.Document` with values from `bindings`.
  """
  @spec fill_template(Document.t(), map()) :: {:ok, Document.t()} | {:error, term()}
  def fill_template(_document, _bindings), do: {:error, :not_implemented}
end

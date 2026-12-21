defmodule HttpClient do
  @moduledoc false
  # A minimal HTTP client for the tests, based on `:httpc` from `:inets`.

  @type response :: %{status: non_neg_integer, body: binary}

  @spec get(URI.t() | String.t()) :: {:ok, response} | {:error, term}
  def get(uri) do
    {:ok, _apps} = Application.ensure_all_started(:inets)

    url = uri |> to_string() |> to_charlist()

    case :httpc.request(:get, {url, []}, [], body_format: :binary) do
      {:ok, {{_version, status, _reason}, _headers, body}} ->
        {:ok, %{status: status, body: body}}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @spec get!(URI.t() | String.t()) :: response
  def get!(uri) do
    case get(uri) do
      {:ok, response} -> response
      {:error, reason} -> raise "GET #{uri} failed: #{inspect(reason)}"
    end
  end
end

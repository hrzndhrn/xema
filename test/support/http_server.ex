defmodule HttpServer do
  @moduledoc false

  @spec start(keyword) :: {:ok, pid}
  def start(opts) do
    {:ok, _apps} = Application.ensure_all_started(:inets)

    root = opts |> Keyword.fetch!(:dir) |> Path.expand() |> to_charlist()

    {:ok, _pid} =
      :inets.start(:httpd,
        port: Keyword.fetch!(opts, :port),
        server_name: ~c"xema_test",
        server_root: root,
        document_root: root,
        bind_address: ~c"localhost",
        modules: [:mod_get]
      )
  end
end

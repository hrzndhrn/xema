defmodule HttpServer do
  @moduledoc false

  import Plug.Conn

  @spec start(keyword) :: {:ok, Bypass.t()}
  def start(opts) do
    # The server is started once for the whole test run from `test_helper.exs`,
    # outside of any test process. Disable the ExUnit integration of Bypass,
    # which would register an `on_exit` callback and verify expectations. The
    # `:espec` integration of Bypass is a no-op.
    Application.put_env(:bypass, :test_framework, :espec)

    dir = Keyword.fetch!(opts, :dir)
    bypass = Bypass.open(port: Keyword.fetch!(opts, :port))

    Bypass.expect(bypass, fn conn -> serve(conn, dir) end)

    {:ok, bypass}
  end

  defp serve(%{method: "GET"} = conn, dir) do
    path = Path.join([dir | conn.path_info])

    if File.regular?(path) do
      send_file(conn, 200, path)
    else
      send_resp(conn, 404, "Not Found")
    end
  end

  defp serve(conn, _dir), do: send_resp(conn, 405, "Method Not Allowed")
end

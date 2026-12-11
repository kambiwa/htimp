defmodule HtimpWeb.PageController do
  use HtimpWeb, :controller

  def home(conn, _params) do
    render(conn, :home)
  end
end

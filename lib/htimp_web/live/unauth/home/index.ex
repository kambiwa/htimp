defmodule HtimpWeb.Unauth.Home.Index do
  use HtimpWeb, :live_view

  def mount(_params, _session, socket) do

    socket =
      socket
      |> assign(:current_scope, nil)
      |> assign(:mobile_menu_open, false)

      
    {:ok, socket}
  end


end

defmodule Admin.Dashboard.Index do
  use HtimpWeb, :live_view



   @impl true
  def mount(_params, _session, socket) do
   socket =
    socket
    |> assign(page_title: "Dashboard")
    |> assign_new(:current_scope, fn -> nil end)
    |> assign(:current_scope, nil)

    {:ok, socket}
  end


end

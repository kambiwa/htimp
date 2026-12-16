defmodule HtimpWeb.Admin.Dashboard.Index do
  use HtimpWeb, :live_view

  alias Htimp.Context.Admissions

  @impl true
  def mount(_params, _session, socket) do
    user = socket.assigns.current_scope.user

    {:ok,
     socket
     |> assign(
       page_title: "Dashboard",
       user_name: user.email,
       user_role: "Institutional account",
       stats: Admissions.dashboard_stats()
     )
     |> stream(:recent_applications, Admissions.recent_applications())}
  end

  def status_class("submitted"),
    do: "bg-slate-100 text-slate-700 dark:bg-slate-800 dark:text-slate-200"

  def status_class("under_review"),
    do: "bg-blue-100 text-blue-800 dark:bg-blue-950 dark:text-blue-200"

  def status_class("more_info_needed"),
    do: "bg-amber-100 text-amber-800 dark:bg-amber-950 dark:text-amber-200"

  def status_class("offered"),
    do: "bg-emerald-100 text-emerald-800 dark:bg-emerald-950 dark:text-emerald-200"

  def status_class("not_successful"),
    do: "bg-red-100 text-red-800 dark:bg-red-950 dark:text-red-200"

  def status_class(_), do: "bg-slate-100 text-slate-700 dark:bg-slate-800 dark:text-slate-200"
end

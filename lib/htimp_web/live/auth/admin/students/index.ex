defmodule HtimpWeb.Admin.Students.Index do
  use HtimpWeb, :live_view

  alias Htimp.Students

  @impl true
  def mount(_params, _session, socket) do
    case Students.dashboard(socket.assigns.current_scope) do
      {:ok, dashboard} ->
        {:ok, assign_dashboard(socket, dashboard, reset?: false)}

      {:error, :unauthorized} ->
        {:ok,
         socket
         |> put_flash(:error, "You do not have permission to view student records.")
         |> redirect(to: ~p"/")}

      {:error, reason} ->
        raise "Unable to load student records: #{inspect(reason)}"
    end
  end

  @impl true
  def handle_event("filter", %{"filter" => params}, socket) do
    params =
      if params["programme_id"] != socket.assigns.filters["programme_id"] do
        Map.put(params, "course_id", "")
      else
        params
      end

    case Students.dashboard(socket.assigns.current_scope, params) do
      {:ok, dashboard} ->
        {:noreply, assign_dashboard(socket, dashboard, reset?: true)}

      {:error, :invalid_filter} ->
        {:noreply,
         put_flash(socket, :error, "Select a valid academic year, programme, and course.")}

      {:error, :unauthorized} ->
        {:noreply, redirect(socket, to: ~p"/")}
    end
  end

  def handle_event("filter", _params, socket) do
    {:noreply, put_flash(socket, :error, "Select valid student filters.")}
  end

  defp assign_dashboard(socket, dashboard, opts) do
    user = socket.assigns.current_scope.user

    socket
    |> assign(
      page_title: "Students",
      user_name: user.email,
      user_role:
        if(dashboard.access.level == :platform,
          do: "Platform administrator",
          else: "Student records access"
        ),
      filter_form: to_form(dashboard.filters, as: :filter),
      filters: dashboard.filters,
      academic_years: dashboard.academic_years,
      programmes: dashboard.programmes,
      courses: dashboard.courses,
      stats: dashboard.stats
    )
    |> stream(:students, dashboard.students, reset: Keyword.get(opts, :reset?, false))
  end

  def year_label(year) do
    "#{year.name} · #{year.institution_name}#{if year.is_current, do: " · Current", else: ""}"
  end

  def programme_label(programme) do
    "#{programme.name} (#{programme.code}) · #{programme.institution_name}"
  end

  def course_label(course) do
    year_level = if course.year_level, do: " · Year #{course.year_level}", else: ""
    "#{course.code} · #{course.name} (#{course.programme_name})#{year_level}"
  end

  def status_class("active"),
    do: "bg-emerald-100 text-emerald-800 dark:bg-emerald-950/60 dark:text-emerald-200"

  def status_class(_status),
    do: "bg-slate-100 text-slate-700 dark:bg-slate-800 dark:text-slate-200"
end

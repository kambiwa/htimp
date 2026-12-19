defmodule HtimpWeb.Student.Dashboard.Index do
  use HtimpWeb, :live_view

  alias Htimp.Finance

  @impl true
  def mount(_params, _session, socket) do
    case Finance.student_dashboard(socket.assigns.current_scope) do
      {:ok, dashboard} ->
        submissions = dashboard.submissions

        {:ok,
         socket
         |> assign(
           page_title: "Student dashboard",
           student: dashboard.student,
           student_name: "#{dashboard.student.first_name} #{dashboard.student.last_name}",
           current_year: Enum.find(dashboard.years, & &1.is_current),
           pending_clearances: Enum.count(submissions, &(&1.status == "pending")),
           approved_clearances: Enum.count(submissions, &(&1.status == "approved"))
         )
         |> stream(:recent_submissions, Enum.take(submissions, 5))}

      {:error, _reason} ->
        {:ok,
         socket
         |> put_flash(:error, "You do not have access to the student dashboard.")
         |> redirect(to: ~p"/")}
    end
  end

  def period_type_label("year"), do: "Year"
  def period_type_label("semester"), do: "Semester"
  def period_type_label("term"), do: "Term"
  def period_type_label("partial"), do: "Partial"

  def status_label("pending"), do: "Awaiting review"
  def status_label("approved"), do: "Paid-up"
  def status_label("rejected"), do: "Resubmission needed"

  def status_class("pending"),
    do: "bg-amber-100 text-amber-900 dark:bg-amber-950/60 dark:text-amber-200"

  def status_class("approved"),
    do: "bg-emerald-100 text-emerald-900 dark:bg-emerald-950/60 dark:text-emerald-200"

  def status_class("rejected"),
    do: "bg-red-100 text-red-900 dark:bg-red-950/60 dark:text-red-200"
end

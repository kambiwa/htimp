defmodule HtimpWeb.Admin.Admissions.Index do
  use HtimpWeb, :live_view

  alias Htimp.Context.Admissions
  alias HtimpWeb.AdmissionsStaff

  @impl true
  def mount(_params, _session, socket) do
    if AdmissionsStaff.staff?(socket.assigns[:current_scope]) do
      {:ok,
       socket
       |> assign(
         page_title: "Applications",
         user_name: socket.assigns.current_scope.user.email,
         user_role: "Admissions staff",
         status_filter: "",
         filter_form: to_form(%{"status" => ""}, as: :filter),
         statuses: Htimp.Admissions.Applicant.review_statuses(),
         selected: nil,
         review_form: nil,
         intakes: [],
         application_count: 0
       )
       |> load()}
    else
      {:ok,
       socket
       |> put_flash(:error, "You do not have access to admissions.")
       |> redirect(to: ~p"/")}
    end
  end

  @impl true
  def handle_event("filter", %{"filter" => %{"status" => status}}, socket) do
    {:noreply,
     socket
     |> assign(
       status_filter: status,
       filter_form: to_form(%{"status" => status}, as: :filter),
       selected: nil,
       review_form: nil,
       intakes: []
     )
     |> load()}
  end

  def handle_event("select", %{"id" => id}, socket) do
    applicant = Admissions.get_applicant!(id)

    {:noreply,
     assign(socket,
       selected: applicant,
       review_form: to_form(Admissions.change_review(applicant), as: :review),
       intakes: Admissions.offer_intakes(applicant)
     )}
  end

  def handle_event(
        "save_review",
        %{"review" => params},
        %{assigns: %{selected: selected}} = socket
      )
      when not is_nil(selected) do
    reviewer_id = socket.assigns.current_scope.user.id

    case Admissions.update_review(selected, params, reviewer_id) do
      {:ok, applicant} ->
        applicant = Admissions.get_applicant!(applicant.id)

        {:noreply,
         socket
         |> put_flash(:info, "Application #{applicant.reference} updated.")
         |> assign(
           selected: applicant,
           review_form: to_form(Admissions.change_review(applicant), as: :review),
           intakes: Admissions.offer_intakes(applicant)
         )
         |> load()}

      {:error, {:offer_email_failed, reason}} ->
        {:noreply,
         put_flash(
           socket,
           :error,
           "The offer was saved, but its email could not be sent: #{inspect(reason)}. Save the offer again to retry."
         )}

      {:error, :decision_finalized} ->
        {:noreply, put_flash(socket, :error, "This application has a final admission decision.")}

      {:error, changeset} ->
        {:noreply, assign(socket, review_form: to_form(changeset, as: :review))}
    end
  end

  defp load(socket) do
    applicants = Admissions.list_applicants(socket.assigns.status_filter)

    socket
    |> assign(application_count: length(applicants))
    |> stream(:applicants, applicants, reset: true)
  end

  def status_label(status), do: Admissions.status_label(status)

  def status_class("submitted"), do: "bg-slate-100 text-slate-700"
  def status_class("under_review"), do: "bg-blue-100 text-blue-800"
  def status_class("more_info_needed"), do: "bg-amber-100 text-amber-800"
  def status_class("offered"), do: "bg-emerald-100 text-emerald-800"
  def status_class("accepted"), do: "bg-teal-100 text-teal-800"
  def status_class("declined"), do: "bg-slate-100 text-slate-700"
  def status_class("not_successful"), do: "bg-red-100 text-red-800"
  def status_class(_), do: "bg-slate-100 text-slate-700"
end

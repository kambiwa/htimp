defmodule HtimpWeb.Admin.Finance.Index do
  use HtimpWeb, :live_view

  alias Htimp.Finance

  @statuses ~w(pending approved rejected)

  @impl true
  def mount(_params, _session, socket) do
    case Finance.list_submissions(socket.assigns.current_scope) do
      {:ok, submissions} ->
        {:ok,
         socket
         |> assign(
           page_title: "Finance",
           user_name: socket.assigns.current_scope.user.email,
           user_role: "Finance officer",
           status_filter: "pending",
           filter_form: to_form(%{"status" => "pending"}, as: :filter),
           submission_count: length(submissions)
         )
         |> stream(:submissions, submissions)}

      {:error, :unauthorized} ->
        {:ok,
         socket
         |> put_flash(:error, "You do not have permission to review fee proofs.")
         |> redirect(to: ~p"/")}

      {:error, reason} ->
        raise "Unable to load finance submissions: #{inspect(reason)}"
    end
  end

  @impl true
  def handle_event("filter", %{"filter" => %{"status" => status}}, socket)
      when status in @statuses do
    {:noreply,
     socket
     |> assign(
       status_filter: status,
       filter_form: to_form(%{"status" => status}, as: :filter)
     )
     |> load_submissions()}
  end

  def handle_event("filter", _params, socket) do
    {:noreply, put_flash(socket, :error, "Select a valid submission status.")}
  end

  def handle_event("review", %{"review" => %{"id" => id, "status" => status} = params}, socket)
      when status in ["approved", "rejected"] do
    case Finance.review_submission(
           socket.assigns.current_scope,
           id,
           status,
           params["review_note"] || ""
         ) do
      {:ok, _submission} ->
        message =
          if status == "approved",
            do: "Fee period marked paid-up.",
            else: "Proof declined. The student can submit a replacement."

        {:noreply,
         socket
         |> put_flash(:info, message)
         |> load_submissions()}

      {:error, :review_note_required} ->
        {:noreply, put_flash(socket, :error, "Add a reason when declining a proof.")}

      {:error, :already_reviewed} ->
        {:noreply, put_flash(socket, :error, "This submission has already been reviewed.")}

      {:error, :not_found} ->
        {:noreply, put_flash(socket, :error, "That submission is unavailable.")}

      {:error, :unauthorized} ->
        {:noreply, redirect(socket, to: ~p"/")}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Could not review the proof: #{inspect(reason)}")}
    end
  end

  def handle_event("review", _params, socket) do
    {:noreply, put_flash(socket, :error, "Select approve or decline for the proof.")}
  end

  defp load_submissions(socket) do
    case Finance.list_submissions(socket.assigns.current_scope, socket.assigns.status_filter) do
      {:ok, submissions} ->
        socket
        |> assign(submission_count: length(submissions))
        |> stream(:submissions, submissions, reset: true)

      {:error, :unauthorized} ->
        redirect(socket, to: ~p"/")

      {:error, reason} ->
        put_flash(socket, :error, "Could not load fee proofs: #{inspect(reason)}")
    end
  end

  def review_form(id), do: to_form(%{"id" => to_string(id), "review_note" => ""}, as: :review)

  def period_type_label("year"), do: "Year"
  def period_type_label("semester"), do: "Semester"
  def period_type_label("term"), do: "Term"
  def period_type_label("partial"), do: "Partial"

  def status_label("pending"), do: "Awaiting review"
  def status_label("approved"), do: "Approved · paid-up"
  def status_label("rejected"), do: "Declined"
end

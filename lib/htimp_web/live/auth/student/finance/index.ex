defmodule HtimpWeb.Student.Finance.Index do
  use HtimpWeb, :live_view

  alias Htimp.Finance

  @upload_opts [accept: ~w(.pdf .jpg .jpeg .png), max_entries: 1, max_file_size: 5_000_000]

  @impl true
  def mount(_params, _session, socket) do
    case Finance.student_dashboard(socket.assigns.current_scope) do
      {:ok, dashboard} ->
        {:ok,
         socket
         |> allow_upload(:proof, @upload_opts)
         |> assign(
           page_title: "Fee clearance",
           student: dashboard.student,
           student_name: "#{dashboard.student.first_name} #{dashboard.student.last_name}",
           years: dashboard.years,
           submission_count: length(dashboard.submissions),
           proof_form: empty_form(dashboard.years)
         )
         |> stream(:submissions, dashboard.submissions)}

      {:error, reason} ->
        message =
          if reason == :student_profile_not_found,
            do: "Your student profile is not linked to this account.",
            else: "You do not have access to student fee clearance."

        {:ok, socket |> put_flash(:error, message) |> redirect(to: ~p"/")}
    end
  end

  @impl true
  def handle_event("validate", %{"proof" => params}, socket) do
    {:noreply, assign(socket, proof_form: to_form(params, as: :proof))}
  end

  def handle_event("validate", _params, socket), do: {:noreply, socket}

  def handle_event("cancel-upload", %{"ref" => ref}, socket) do
    {:noreply, cancel_upload(socket, :proof, ref)}
  end

  def handle_event("save", %{"proof" => params}, socket) do
    upload = socket.assigns.uploads.proof

    cond do
      upload.entries == [] ->
        {:noreply, put_flash(socket, :error, "Upload a proof of payment before submitting.")}

      upload.errors != [] or Enum.any?(upload.entries, &(upload_errors(upload, &1) != [])) ->
        {:noreply, put_flash(socket, :error, "Use a PDF, JPG or PNG file up to 5 MB.")}

      true ->
        save_submission(socket, params)
    end
  end

  def handle_event("save", _params, socket) do
    {:noreply, put_flash(socket, :error, "Enter the fee period details and attach a proof.")}
  end

  defp save_submission(socket, params) do
    results =
      consume_uploaded_entries(socket, :proof, fn %{path: path}, entry ->
        {:ok, Finance.create_submission(socket.assigns.current_scope, params, path, entry)}
      end)

    case results do
      [{:ok, _submission}] ->
        {:ok, dashboard} = Finance.student_dashboard(socket.assigns.current_scope)

        {:noreply,
         socket
         |> assign(
           years: dashboard.years,
           submission_count: length(dashboard.submissions),
           proof_form: empty_form(dashboard.years)
         )
         |> stream(:submissions, dashboard.submissions, reset: true)
         |> put_flash(:info, "Proof submitted. Finance will review your fee-period clearance.")}

      [{:error, %Ecto.Changeset{} = changeset}] ->
        {:noreply, assign(socket, proof_form: to_form(changeset, as: :proof))}

      [{:error, :invalid_file}] ->
        {:noreply, put_flash(socket, :error, "The uploaded file is invalid.")}

      [{:error, {:file_storage, reason}}] ->
        {:noreply, put_flash(socket, :error, "Could not save your proof: #{inspect(reason)}")}

      [{:error, reason}] ->
        {:noreply, put_flash(socket, :error, "Could not submit proof: #{inspect(reason)}")}

      _ ->
        {:noreply, put_flash(socket, :error, "No proof file was received. Please try again.")}
    end
  end

  defp empty_form([year | _years]) do
    to_form(
      %{
        "academic_year_id" => to_string(year.id),
        "period_type" => "semester",
        "period_label" => ""
      },
      as: :proof
    )
  end

  defp empty_form([]) do
    to_form(
      %{"academic_year_id" => "", "period_type" => "semester", "period_label" => ""},
      as: :proof
    )
  end

  def period_type_label("year"), do: "Year"
  def period_type_label("semester"), do: "Semester"
  def period_type_label("term"), do: "Term"
  def period_type_label("partial"), do: "Partial"

  def status_label("pending"), do: "Awaiting finance review"
  def status_label("approved"), do: "Approved · paid-up"
  def status_label("rejected"), do: "Declined · resubmission needed"

  def upload_error_text(:too_large), do: "The file must be 5 MB or smaller."
  def upload_error_text(:not_accepted), do: "Upload a PDF, JPG or PNG file."
  def upload_error_text(_), do: "The file could not be uploaded."
end

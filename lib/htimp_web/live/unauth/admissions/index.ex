defmodule HtimpWeb.Unauth.Admissions.Index do
  use HtimpWeb, :live_view

  alias Htimp.Context.Admissions

  @steps [{1, "Programme"}, {2, "About you"}, {3, "Education"}, {4, "Documents"}, {5, "Review"}]

  # {kind, label, required?}. `supporting` is optional.
  @documents [
    {:id_document, "National Registration Card or passport", true},
    {:results, "Grade 12 certificate or statement of results", true},
    {:supporting,
     "Council registration certificate (abridged applicants) or other supporting document", false}
  ]

  @upload_opts [accept: ~w(.pdf .jpg .jpeg .png), max_entries: 1, max_file_size: 5_000_000]

  @impl true
  def mount(params, _session, socket) do
    programmes = Admissions.programmes()
    programme = if valid_programme?(programmes, params["programme"]), do: params["programme"]
    attrs = if programme, do: %{"programme" => programme}, else: %{}

    socket =
      Enum.reduce(@documents, socket, fn {kind, _label, _req}, acc ->
        allow_upload(acc, kind, @upload_opts)
      end)

    {:ok,
     socket
     |> assign_new(:current_scope, fn -> nil end)
     |> assign(
       page_title: "Admissions",
       steps: @steps,
       documents: @documents,
       programme_name: Enum.map(programmes, & &1.name),
       programmes: programmes,
       step: 1,
       attrs: attrs,
       doc_error: nil,
       submitted: nil
     )
     |> assign_form(1, false)}
  end

  @impl true
  def handle_event("validate", %{"applicant" => params}, socket) do
    attrs = Map.merge(socket.assigns.attrs, params)

    {:noreply,
     socket |> assign(attrs: attrs, doc_error: nil) |> assign_form(socket.assigns.step, false)}
  end

  # Fired by upload inputs when no applicant params are present.
  def handle_event("validate", _params, socket), do: {:noreply, socket}

  # The form's single submit button: "Continue" on steps 1-4, "Submit" on step 5.
  def handle_event("advance", params, socket) do
    event = if socket.assigns.step == 5, do: "submit", else: "next"
    handle_event(event, params, socket)
  end

  def handle_event("next", params, socket) do
    socket = merge_attrs(socket, params)
    step = socket.assigns.step

    case step_error(socket, step) do
      nil ->
        {:noreply,
         socket |> assign(step: step + 1, doc_error: nil) |> assign_form(step + 1, false)}

      :form ->
        {:noreply, assign_form(socket, step, true)}

      message ->
        {:noreply, socket |> assign(doc_error: message) |> assign_form(step, false)}
    end
  end

  def handle_event("back", _params, socket) do
    step = max(socket.assigns.step - 1, 1)
    {:noreply, socket |> assign(step: step, doc_error: nil) |> assign_form(step, false)}
  end

  def handle_event("cancel-upload", %{"ref" => ref, "kind" => kind}, socket) do
    case Enum.find(@documents, fn {k, _, _} -> Atom.to_string(k) == kind end) do
      {k, _, _} -> {:noreply, cancel_upload(socket, k, ref)}
      nil -> {:noreply, socket}
    end
  end

  def handle_event("submit", params, socket) do
    socket = merge_attrs(socket, params)

    # Walk the steps in order and stop at the first one that is not complete.
    case Enum.find(1..5, fn s -> step_error(socket, s) != nil end) do
      nil -> save(socket, socket.assigns.attrs)
      s -> {:noreply, socket |> assign(step: s) |> flag(s)}
    end
  end

  # Steps 4 and 5 may not post any "applicant" fields, so don't require the key.
  defp merge_attrs(socket, params) do
    assign(socket, attrs: Map.merge(socket.assigns.attrs, Map.get(params, "applicant", %{})))
  end

  defp flag(socket, s) do
    case step_error(socket, s) do
      :form -> assign_form(socket, s, true)
      message -> socket |> assign(doc_error: message) |> assign_form(s, false)
    end
  end

  defp save(socket, attrs) do
    reference = Admissions.new_reference()

    documents =
      Enum.reduce(@documents, %{}, fn {kind, _label, _req}, acc ->
        stored =
          consume_uploaded_entries(socket, kind, fn %{path: path}, entry ->
            {:ok, Admissions.store_upload(reference, Atom.to_string(kind), path, entry)}
          end)

        case stored do
          [relative | _] -> Map.put(acc, Atom.to_string(kind), relative)
          [] -> acc
        end
      end)

    case Admissions.create_applicant(reference, attrs, documents) do
      {:ok, applicant} ->
        {:noreply, assign(socket, submitted: applicant)}

      {:error, changeset} ->
        {:noreply,
         assign(socket, form: to_form(%{changeset | action: :validate}, as: :applicant))}
    end
  end

  # nil when the step is complete, :form when the form has errors, or a message.
  defp step_error(socket, 1) do
    if valid_programme?(socket.assigns.programmes, socket.assigns.attrs["programme"]),
      do: nil,
      else: :form
  end

  defp step_error(socket, step) when step in [2, 3, 5] do
    if Admissions.change_applicant_step(socket.assigns.attrs, step).valid?, do: nil, else: :form
  end

  defp step_error(socket, 4) do
    missing =
      for {kind, label, true} <- @documents,
          socket.assigns.uploads[kind].entries == [],
          do: label

    errors =
      Enum.flat_map(@documents, fn {kind, _l, _r} ->
        upload = socket.assigns.uploads[kind]
        upload.errors ++ Enum.flat_map(upload.entries, &upload_errors(upload, &1))
      end)

    cond do
      errors != [] -> "One of your files is not allowed. Use PDF, JPG or PNG up to 5 MB."
      missing != [] -> "Please add: " <> Enum.join(missing, "; ") <> "."
      true -> nil
    end
  end

  defp assign_form(socket, step, show_errors?) do
    changeset = Admissions.change_applicant_step(socket.assigns.attrs, step)
    changeset = if show_errors?, do: %{changeset | action: :validate}, else: changeset
    assign(socket, form: to_form(changeset, as: :applicant))
  end

  # defp valid_programme?(programmes, code),
  #   do: Enum.any?(programmes, fn {_name, c} -> c == code end)

  defp valid_programme?(programmes, code),
    do: Enum.any?(programmes, &(&1.id == code))

  def abridged?(form), do: form[:programme].value == "abridged"

  def programme_name(id),
    do: Htimp.Admissions.Applicant.programme_name(Admissions.programmes(), id)

  def upload_error_text(:too_large), do: "File is larger than 5 MB"
  def upload_error_text(:not_accepted), do: "Use a PDF, JPG or PNG file"
  def upload_error_text(:too_many_files), do: "Only one file per document"
  def upload_error_text(_), do: "Upload failed"
end

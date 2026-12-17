defmodule Htimp.Context.Admissions do
  @moduledoc """
  The Admissions context.
  """

  import Ecto.Query, warn: false

  alias Htimp.Repo
  alias Htimp.Admissions.Applicant
  alias Htimp.Schema.Programme

  @qualification_fields ~w(
    school_name
    exam_year
    results_summary
    next_of_kin_name
    next_of_kin_phone
    council_reg_no
    employer
    declaration
  )
  @tracking_status_labels %{
    "submitted" => "Received",
    "under_review" => "Under review",
    "more_info_needed" => "More information needed",
    "offered" => "Offer made",
    "not_successful" => "Not successful"
  }

  ## Applicants

  @doc """
  Returns applications, optionally filtered by status.
  """
  def list_applicants(status_filter \\ "") when is_binary(status_filter) do
    query =
      from applicant in Applicant,
        left_join: programme in Programme,
        on: programme.id == applicant.programme_id,
        order_by: [desc: applicant.inserted_at],
        select: %{applicant | programme: programme.name, reference: applicant.reference_no}

    query =
      if status_filter == "" do
        query
      else
        where(query, [applicant, _programme], applicant.status == ^status_filter)
      end

    Repo.all(query)
  end

  def get_applicant!(id) do
    Repo.one!(
      from applicant in Applicant,
        left_join: programme in Programme,
        on: programme.id == applicant.programme_id,
        where: applicant.id == ^id,
        select: %{applicant | programme: programme.name, reference: applicant.reference_no}
    )
  end

  def statuses, do: Applicant.statuses()

  def change_review(%Applicant{} = applicant, attrs \\ %{}) do
    Applicant.review_changeset(applicant, attrs)
  end

  def update_review(%Applicant{} = applicant, attrs, reviewer_id) do
    applicant
    |> Applicant.review_changeset(attrs)
    |> Ecto.Changeset.put_change(:reviewed_by_id, reviewer_id)
    |> Ecto.Changeset.put_change(:reviewed_at, DateTime.utc_now(:second))
    |> Repo.update()
  end

  @doc """
  Returns an `%Ecto.Changeset{}` for tracking applicant changes.
  """
  def change_applicant(%Applicant{} = applicant, attrs \\ %{}) do
    Applicant.changeset(applicant, attrs)
  end

  @doc """
  Returns a changeset for the application wizard, validated for the given step.

  Takes a plain attrs map (string keys), as held in the LiveView assigns.
  """
  def change_applicant_step(attrs, step) when is_map(attrs) and is_integer(step) do
    Applicant.step_changeset(%Applicant{}, attrs, step)
  end

  @doc """
  Creates an applicant from the wizard.

  `documents` is a map of `kind => relative path`, as returned by `store_upload/4`.
  The full (step 5) validation runs before the insert.
  """
  def create_applicant(reference, attrs, documents) do
    case Enum.find(get_programmes(), &(&1.code == attrs["programme"])) do
      nil ->
        changeset =
          Applicant.step_changeset(%Applicant{}, attrs, 5)
          |> Ecto.Changeset.add_error(:programme, "is invalid")

        {:error, changeset}

      programme ->
        qualifications =
          attrs
          |> Map.take(@qualification_fields)
          |> Map.update("declaration", false, &(&1 == "true"))
          |> Map.put("documents", documents)

        application =
          %Applicant{
            institution_id: programme.institution_id,
            programme_id: programme.id,
            reference_no: reference,
            reference: reference,
            programme: programme.code,
            documents: documents,
            qualifications: qualifications,
            status: "submitted",
            submitted_at: DateTime.utc_now() |> DateTime.truncate(:second)
          }

        attrs =
          attrs
          |> Map.put("phone_no", attrs["phone"])
          |> Map.put("nrc_no", attrs["nrc_number"])

        application
        |> Applicant.changeset(attrs)
        |> Repo.insert()
    end
  end

  @doc """
  Finds an application by its reference number and the applicant's email.
  """
  def get_for_tracking(reference, email) when is_binary(reference) and is_binary(email) do
    reference = reference |> String.trim() |> String.upcase()
    email = String.trim(email)

    if reference == "" or email == "" do
      nil
    else
      Repo.one(
        from applicant in Applicant,
          left_join: programme in Programme,
          on: programme.id == applicant.programme_id,
          where: applicant.reference_no == ^reference and applicant.email == ^email,
          select: %{
            reference: applicant.reference_no,
            first_name: applicant.first_name,
            last_name: applicant.last_name,
            programme: programme.code,
            status: applicant.status,
            staff_note: applicant.decision_notes
          }
      )
    end
  end

  def get_for_tracking(_reference, _email), do: nil

  def document_path(%Applicant{} = applicant, kind)
      when kind in ~w(id_document results supporting) do
    case get_in(applicant.qualifications || %{}, ["documents", kind]) do
      relative_path when is_binary(relative_path) and relative_path != "" ->
        if Path.type(relative_path) == :relative and
             Enum.all?(Path.split(relative_path), &(&1 not in [".", ".."])) do
          Path.expand(relative_path, uploads_root())
        end

      _ ->
        nil
    end
  end

  def document_path(_applicant, _kind), do: nil

  def status_label(status), do: Map.get(@tracking_status_labels, status, "Status unavailable")

  @doc """
  Returns live dashboard totals for the institution.
  """
  def dashboard_stats do
    %{
      applications: Repo.aggregate(Applicant, :count, :id),
      open_applications:
        Repo.aggregate(
          from(applicant in Applicant,
            where: applicant.status in ["submitted", "under_review", "more_info_needed"]
          ),
          :count,
          :id
        ),
      students: Repo.one(from student in "students", select: count(field(student, :id))),
      programmes: Repo.aggregate(Programme, :count, :id),
      staff: Repo.one(from staff in "staff_members", select: count(field(staff, :id)))
    }
  end

  @doc """
  Returns the most recently submitted applications for the dashboard.
  """
  def recent_applications(limit \\ 6) when is_integer(limit) and limit > 0 do
    Repo.all(
      from applicant in Applicant,
        left_join: programme in Programme,
        on: programme.id == applicant.programme_id,
        order_by: [desc: applicant.inserted_at],
        limit: ^limit,
        select: %{
          id: applicant.id,
          reference: applicant.reference_no,
          first_name: applicant.first_name,
          last_name: applicant.last_name,
          programme: programme.name,
          status: applicant.status,
          inserted_at: applicant.inserted_at
        }
    )
  end

  @doc """
  Generates a short, human-friendly application reference, e.g. `HTIMP-7K2QX9AB`.
  """
  def new_reference do
    suffix =
      6
      |> :crypto.strong_rand_bytes()
      |> Base.encode32(padding: false)
      |> binary_part(0, 8)

    "HTIMP-" <> suffix
  end

  ## Uploads

  @doc """
  Copies an uploaded temp file into the uploads directory.

  Returns the path relative to the uploads root, e.g. `HTIMP-7K2QX9AB/results.pdf`.
  """
  def store_upload(reference, kind, path, entry) do
    ext = entry.client_name |> Path.extname() |> String.downcase()
    relative = Path.join(reference, kind <> ext)
    destination = Path.join(uploads_root(), relative)

    File.mkdir_p!(Path.dirname(destination))
    File.cp!(path, destination)

    relative
  end

  defp uploads_root do
    Application.get_env(:htimp, :upload_dir, "priv/uploads")
  end

  ## Programmes

  @doc """
  Returns programmes as maps for the application wizard.

  `id` is the programme code, which is what the applicant record stores.
  """
  def programmes do
    Enum.map(get_programmes(), fn p ->
      %{id: p.code, name: p.name, duration: duration_label(p.duration_months)}
    end)
  end

  defp duration_label(nil), do: nil
  defp duration_label(1), do: "1 month"

  defp duration_label(months) when months >= 12 and rem(months, 12) == 0 do
    case div(months, 12) do
      1 -> "1 year"
      years -> "#{years} years"
    end
  end

  defp duration_label(months), do: "#{months} months"

  @doc """
  Returns all programmes, ordered by name.
  """
  def get_programmes do
    Repo.all(from p in Programme, order_by: p.name)
  end
end

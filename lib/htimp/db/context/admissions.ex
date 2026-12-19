defmodule Htimp.Context.Admissions do
  @moduledoc """
  The Admissions context.
  """

  import Ecto.Query, warn: false

  alias Htimp.Repo
  alias Htimp.Accounts.User
  alias Htimp.Accounts.UserNotifier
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
    "accepted" => "Offer accepted",
    "declined" => "Offer declined",
    "not_successful" => "Not successful",
    "registered" => "Registered student"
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

  def update_review(%Applicant{status: status}, _attrs, _reviewer_id)
      when status in ["accepted", "declined", "registered"] do
    {:error, :decision_finalized}
  end

  def update_review(%Applicant{} = applicant, attrs, reviewer_id) do
    changeset =
      applicant
      |> Applicant.review_changeset(attrs)
      |> Ecto.Changeset.put_change(:reviewed_by_id, reviewer_id)
      |> Ecto.Changeset.put_change(:reviewed_at, DateTime.utc_now(:second))

    if Ecto.Changeset.get_field(changeset, :status) == "offered" do
      issue_offer(applicant, changeset)
    else
      applicant
      |> Applicant.review_changeset(attrs)
      |> Ecto.Changeset.put_change(:reviewed_by_id, reviewer_id)
      |> Ecto.Changeset.put_change(:reviewed_at, DateTime.utc_now(:second))
      |> Ecto.Changeset.put_change(:offer_response_token_hash, nil)
      |> Ecto.Changeset.put_change(:offer_expires_at, nil)
      |> Ecto.Changeset.put_change(:registration_token_hash, nil)
      |> Ecto.Changeset.put_change(:registration_expires_at, nil)
      |> Repo.update()
    end
  end

  def offer_intakes(%Applicant{institution_id: institution_id}) do
    Repo.all(
      from year in "academic_years",
        where: year.institution_id == ^institution_id,
        order_by: [desc: year.is_current, desc: year.starts_on],
        select: %{id: year.id, name: year.name, is_current: year.is_current}
    )
  end

  def get_offer_by_token(token) when is_binary(token) do
    token_hash = token_hash(token)
    now = DateTime.utc_now(:second)

    Repo.one(
      from applicant in Applicant,
        join: programme in Programme,
        on: programme.id == applicant.programme_id,
        join: year in "academic_years",
        on: year.id == applicant.academic_year_id,
        where:
          applicant.status == "offered" and applicant.offer_response_token_hash == ^token_hash and
            applicant.offer_expires_at > ^now,
        select: %{
          id: applicant.id,
          first_name: applicant.first_name,
          last_name: applicant.last_name,
          email: applicant.email,
          reference: applicant.reference_no,
          programme: programme.name,
          intake: year.name
        }
    )
  end

  def get_offer_by_token(_token), do: nil

  def respond_to_offer(token, decision) when decision in ["accept", "decline"] do
    token_hash = token_hash(token)
    now = DateTime.utc_now(:second)

    Repo.transact(fn ->
      applicant =
        Repo.one(
          from applicant in Applicant,
            where:
              applicant.status == "offered" and
                applicant.offer_response_token_hash == ^token_hash and
                applicant.offer_expires_at > ^now,
            lock: "FOR UPDATE"
        )

      case applicant do
        %Applicant{} when decision == "accept" ->
          registration_token = new_action_token()

          changeset =
            Ecto.Changeset.change(applicant,
              status: "accepted",
              offer_response_token_hash: nil,
              offer_expires_at: nil,
              registration_token_hash: token_hash(registration_token),
              registration_expires_at: DateTime.add(now, 7, :day)
            )

          with {:ok, _applicant} <- Repo.update(changeset) do
            {:ok, %{decision: :accepted, registration_token: registration_token}}
          end

        %Applicant{} when decision == "decline" ->
          changeset =
            Ecto.Changeset.change(applicant,
              status: "declined",
              offer_response_token_hash: nil,
              offer_expires_at: nil
            )

          with {:ok, _applicant} <- Repo.update(changeset) do
            {:ok, %{decision: :declined}}
          end

        nil ->
          {:error, :invalid_or_expired_offer}
      end
    end)
  end

  def respond_to_offer(_token, _decision), do: {:error, :invalid_or_expired_offer}

  def student_registration_url(token), do: registration_url(token)

  def send_student_registration_instructions(email, url) do
    UserNotifier.deliver_student_registration(email, url)
  end

  def registration_application(token) when is_binary(token) do
    token_hash = token_hash(token)
    now = DateTime.utc_now(:second)

    case Repo.one(
           from applicant in Applicant,
             join: programme in Programme,
             on: programme.id == applicant.programme_id,
             join: year in "academic_years",
             on: year.id == applicant.academic_year_id,
             where:
               applicant.status == "accepted" and
                 applicant.registration_token_hash == ^token_hash and
                 applicant.registration_expires_at > ^now,
             select: %{
               id: applicant.id,
               institution_id: applicant.institution_id,
               academic_year_id: applicant.academic_year_id,
               programme_id: applicant.programme_id,
               first_name: applicant.first_name,
               last_name: applicant.last_name,
               email: applicant.email,
               phone_no: applicant.phone_no,
               nrc_no: applicant.nrc_no,
               date_of_birth: applicant.date_of_birth,
               gender: applicant.gender,
               address: applicant.address,
               qualifications: applicant.qualifications,
               reference: applicant.reference_no,
               programme: programme.name,
               intake: year.name
             }
         ) do
      nil ->
        nil

      application ->
        Map.put(
          application,
          :account_exists?,
          Repo.exists?(from user in User, where: user.email == ^application.email)
        )
    end
  end

  def registration_application(_token), do: nil

  def complete_student_registration(scope, token, attrs \\ %{})

  def complete_student_registration(scope, token, attrs)
      when is_binary(token) and is_map(attrs) do
    registration_hash = token_hash(token)
    now = DateTime.utc_now(:second)

    Repo.transact(fn ->
      application =
        Repo.one(
          from applicant in Applicant,
            where:
              applicant.status == "accepted" and
                applicant.registration_token_hash == ^registration_hash and
                applicant.registration_expires_at > ^now,
            lock: "FOR UPDATE"
        )

      with %Applicant{} <- application,
           {:ok, user} <- registration_user(scope, application, attrs),
           {:ok, student} <- provision_student(application, user),
           {:ok, _application} <-
             Repo.update(
               Ecto.Changeset.change(application,
                 status: "registered",
                 user_id: user.id,
                 registration_token_hash: nil,
                 registration_expires_at: nil
               )
             ) do
        {:ok, student}
      else
        nil -> {:error, :invalid_or_expired_registration}
        {:error, _reason} = error -> error
      end
    end)
  end

  def complete_student_registration(_scope, _token, _attrs), do: {:error, :invalid_registration}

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

  defp issue_offer(applicant, changeset) do
    academic_year_id = Ecto.Changeset.get_field(changeset, :academic_year_id)
    response_token = new_action_token()

    changeset =
      changeset
      |> Ecto.Changeset.put_change(:offer_response_token_hash, token_hash(response_token))
      |> Ecto.Changeset.put_change(
        :offer_expires_at,
        DateTime.add(DateTime.utc_now(:second), 7, :day)
      )

    with true <- not is_nil(academic_year_id),
         true <- academic_year_for_institution?(academic_year_id, applicant.institution_id),
         {:ok, applicant} <- Repo.update(changeset),
         year_name <- academic_year_name(academic_year_id),
         url <- offer_response_url(response_token),
         {:ok, _email} <- UserNotifier.deliver_admission_offer(applicant, year_name, url) do
      {:ok, get_applicant!(applicant.id)}
    else
      false ->
        {:error,
         applicant
         |> Applicant.review_changeset(%{"status" => "offered"})
         |> Ecto.Changeset.add_error(
           :academic_year_id,
           "must be a valid intake for this institution"
         )}

      {:error, %Ecto.Changeset{} = changeset} ->
        {:error, changeset}

      {:error, reason} ->
        {:error, {:offer_email_failed, reason}}
    end
  end

  defp academic_year_for_institution?(id, institution_id) do
    Repo.exists?(
      from year in "academic_years",
        where: year.id == ^id and year.institution_id == ^institution_id
    )
  end

  defp academic_year_name(id) do
    Repo.one(from year in "academic_years", where: year.id == ^id, select: year.name)
  end

  defp offer_response_url(token) do
    HtimpWeb.Endpoint.url() <>
      "/admissions/respond?" <> URI.encode_query(%{"token" => token})
  end

  defp registration_url(token) do
    HtimpWeb.Endpoint.url() <>
      "/users/register?" <> URI.encode_query(%{"token" => token})
  end

  defp new_action_token do
    :crypto.strong_rand_bytes(32)
    |> Base.url_encode64(padding: false)
  end

  defp token_hash(token), do: :crypto.hash(:sha256, token)

  defp registration_user(%{user: %User{} = user}, application, _attrs) do
    cond do
      user.status != "active" ->
        {:error, :inactive_account}

      String.downcase(user.email) != String.downcase(application.email) ->
        {:error, :account_email_mismatch}

      user.institution_id != application.institution_id ->
        if is_nil(user.institution_id) do
          user
          |> Ecto.Changeset.change(
            institution_id: application.institution_id,
            confirmed_at: user.confirmed_at || DateTime.utc_now(:second)
          )
          |> Repo.update()
        else
          {:error, :institution_mismatch}
        end

      true ->
        if is_nil(user.confirmed_at) do
          user
          |> Ecto.Changeset.change(confirmed_at: DateTime.utc_now(:second))
          |> Repo.update()
        else
          {:ok, user}
        end
    end
  end

  defp registration_user(_scope, application, attrs) do
    if Repo.get_by(User, email: application.email) do
      {:error, :account_exists}
    else
      attrs =
        attrs
        |> Map.put("email", application.email)
        |> Map.put("first_name", application.first_name)
        |> Map.put("last_name", application.last_name)
        |> Map.put("phone_no", application.phone_no)

      %User{}
      |> User.registration_changeset(attrs)
      |> Ecto.Changeset.put_change(:institution_id, application.institution_id)
      |> Ecto.Changeset.put_change(:confirmed_at, DateTime.utc_now(:second))
      |> Repo.insert()
    end
  end

  defp provision_student(application, user) do
    cond do
      application.user_id not in [nil, user.id] ->
        {:error, :application_already_linked}

      Repo.exists?(from student in "students", where: student.application_id == ^application.id) ->
        {:error, :student_already_registered}

      true ->
        with {:ok, user} <- ensure_institution(user, application.institution_id),
             {:ok, role_id} <- student_role_id(application.institution_id),
             {:ok, student} <- insert_student(application, user),
             :ok <- assign_student_role(user.id, role_id),
             :ok <- insert_enrolment(student.id, application) do
          {:ok, student}
        end
    end
  end

  defp ensure_institution(%User{institution_id: institution_id} = user, institution_id),
    do: {:ok, user}

  defp ensure_institution(%User{institution_id: nil} = user, institution_id) do
    user
    |> Ecto.Changeset.change(institution_id: institution_id)
    |> Repo.update()
  end

  defp ensure_institution(_user, _institution_id), do: {:error, :institution_mismatch}

  defp student_role_id(institution_id) do
    role_id =
      Repo.one(
        from role in "roles",
          where: role.slug == "student" and role.institution_id == ^institution_id,
          select: role.id
      )

    if role_id, do: {:ok, role_id}, else: {:error, :student_role_not_configured}
  end

  defp insert_student(application, user) do
    %{rows: [[sequence]]} = Repo.query!("SELECT nextval('student_number_seq')")

    student_no =
      "HTIMP-#{Date.utc_today().year}-#{String.pad_leading(to_string(sequence), 6, "0")}"

    qualifications = application.qualifications || %{}
    now = DateTime.utc_now(:second)

    student = %{
      institution_id: application.institution_id,
      user_id: user.id,
      application_id: application.id,
      student_no: student_no,
      first_name: application.first_name,
      last_name: application.last_name,
      date_of_birth: application.date_of_birth,
      gender: application.gender,
      nrc_no: application.nrc_no,
      phone_no: application.phone_no,
      address: application.address,
      next_of_kin: %{
        "name" => qualifications["next_of_kin_name"],
        "phone" => qualifications["next_of_kin_phone"]
      },
      status: "active",
      admitted_on: Date.utc_today(),
      inserted_at: now,
      updated_at: now
    }

    case Repo.insert_all("students", [student], returning: [:id, :student_no]) do
      {1, [inserted]} -> {:ok, inserted}
      {_count, _rows} -> {:error, :student_creation_failed}
    end
  end

  defp assign_student_role(user_id, role_id) do
    now = DateTime.utc_now(:second)

    Repo.insert_all(
      "user_roles",
      [%{user_id: user_id, role_id: role_id, inserted_at: now}],
      on_conflict: :nothing,
      conflict_target: [:user_id, :role_id]
    )

    :ok
  end

  defp insert_enrolment(student_id, application) do
    now = DateTime.utc_now(:second)

    case Repo.insert_all("enrolments", [
           %{
             student_id: student_id,
             programme_id: application.programme_id,
             academic_year_id: application.academic_year_id,
             year_level: 1,
             status: "enrolled",
             enrolled_on: Date.utc_today(),
             inserted_at: now,
             updated_at: now
           }
         ]) do
      {1, _} -> :ok
      {_count, _rows} -> {:error, :enrolment_creation_failed}
    end
  end

  @doc """
  Returns all programmes, ordered by name.
  """
  def get_programmes do
    Repo.all(from p in Programme, order_by: p.name)
  end
end

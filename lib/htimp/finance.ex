defmodule Htimp.Finance do
  @moduledoc """
  Student-submitted proof-of-payment review and fee-period clearance.
  """

  import Ecto.Query, warn: false

  alias Ecto.Changeset
  alias Htimp.Accounts.User
  alias Htimp.Finance.FeeClearanceSubmission
  alias Htimp.Repo

  @period_types ~w(year semester term partial)
  @statuses ~w(pending approved rejected)
  @allowed_uploads %{
    ".pdf" => "application/pdf",
    ".jpg" => "image/jpeg",
    ".jpeg" => "image/jpeg",
    ".png" => "image/png"
  }

  def period_types, do: @period_types

  def student_account?(scope) do
    match?({:ok, _student}, student_for_scope(scope))
  end

  def student_dashboard(scope) do
    with {:ok, student} <- student_for_scope(scope) do
      years =
        Repo.all(
          from year in "academic_years",
            where: year.institution_id == ^student.institution_id,
            order_by: [desc: year.is_current, desc: year.starts_on],
            select: %{id: year.id, name: year.name, is_current: year.is_current}
        )

      submissions =
        Repo.all(
          from submission in FeeClearanceSubmission,
            join: year in "academic_years",
            on: year.id == submission.academic_year_id,
            where: submission.student_id == ^student.id,
            order_by: [desc: submission.inserted_at],
            select: %{
              id: submission.id,
              year_name: year.name,
              period_type: submission.period_type,
              period_label: submission.period_label,
              proof_filename: submission.proof_filename,
              status: submission.status,
              review_note: submission.review_note,
              inserted_at: submission.inserted_at
            }
        )

      {:ok, %{student: student, years: years, submissions: submissions}}
    end
  end

  def create_submission(scope, attrs, temp_path, upload) when is_map(attrs) do
    with {:ok, student} <- student_for_scope(scope),
         {:ok, year_id} <- academic_year_id(attrs["academic_year_id"], student.institution_id),
         {:ok, proof} <- store_proof(student.id, temp_path, upload) do
      changeset =
        FeeClearanceSubmission.changeset(%FeeClearanceSubmission{}, %{
          institution_id: student.institution_id,
          student_id: student.id,
          academic_year_id: year_id,
          period_type: attrs["period_type"],
          period_label: attrs["period_label"],
          proof_path: proof.path,
          proof_filename: proof.filename,
          content_type: proof.content_type,
          size_bytes: proof.size_bytes
        })

      case Repo.insert(changeset) do
        {:ok, submission} ->
          {:ok, submission}

        {:error, %Changeset{} = changeset} ->
          File.rm(proof.absolute_path)
          {:error, changeset}
      end
    end
  end

  def list_submissions(scope, status \\ "pending")

  def list_submissions(scope, status) when status in @statuses do
    with {:ok, access} <- finance_access(scope) do
      query =
        from submission in FeeClearanceSubmission,
          join: student in "students",
          on: student.id == submission.student_id,
          join: year in "academic_years",
          on: year.id == submission.academic_year_id,
          order_by: [asc: submission.inserted_at],
          select: %{
            id: submission.id,
            student_id: student.id,
            student_no: student.student_no,
            first_name: student.first_name,
            last_name: student.last_name,
            academic_year: year.name,
            period_type: submission.period_type,
            period_label: submission.period_label,
            proof_filename: submission.proof_filename,
            status: submission.status,
            review_note: submission.review_note,
            inserted_at: submission.inserted_at
          }

      query =
        case access.level do
          :platform ->
            query

          :institution ->
            where(query, [submission], submission.institution_id == ^access.institution_id)
        end

      {:ok, Repo.all(where(query, [submission], submission.status == ^status))}
    end
  end

  def list_submissions(_scope, _status), do: {:error, :invalid_status}

  def review_submission(scope, id, status, note)
      when status in ["approved", "rejected"] and is_binary(note) do
    with {:ok, access} <- finance_access(scope),
         {:ok, id} <- parse_id(id),
         :ok <- validate_review_note(status, note) do
      Repo.transact(fn ->
        case manageable_submission(access, id) do
          %FeeClearanceSubmission{status: "pending"} = submission ->
            changeset =
              FeeClearanceSubmission.review_changeset(submission, %{
                status: status,
                reviewed_by_id: access.user.id,
                reviewed_at: DateTime.utc_now(:second),
                review_note: String.trim(note)
              })

            case Repo.update(changeset) do
              {:ok, submission} -> {:ok, submission}
              {:error, changeset} -> {:error, changeset}
            end

          %FeeClearanceSubmission{} ->
            {:error, :already_reviewed}

          nil ->
            {:error, :not_found}
        end
      end)
    else
      {:error, _reason} = error -> error
    end
  end

  def review_submission(_scope, _id, _status, _note), do: {:error, :invalid_review}

  def get_proof(scope, id) do
    with {:ok, id} <- parse_id(id),
         %FeeClearanceSubmission{} = submission <- Repo.get(FeeClearanceSubmission, id),
         :ok <- can_access_submission?(scope, submission),
         {:ok, path} <- safe_upload_path(submission.proof_path),
         true <- File.regular?(path) do
      {:ok, submission, path}
    else
      {:error, _reason} = error -> error
      _ -> {:error, :not_found}
    end
  end

  defp finance_access(%{user: %User{id: id}}) when not is_nil(id) do
    case Repo.get(User, id) do
      %User{status: "active", institution_id: institution_id} = user ->
        cond do
          has_role?(user.id, "super_admin", nil) ->
            {:ok, %{level: :platform, user: user}}

          is_integer(institution_id) and
              (has_role?(user.id, "admin", institution_id) or
                 has_role?(user.id, "finance_officer", institution_id)) ->
            {:ok, %{level: :institution, user: user, institution_id: institution_id}}

          true ->
            {:error, :unauthorized}
        end

      _ ->
        {:error, :unauthorized}
    end
  end

  defp finance_access(_scope), do: {:error, :unauthorized}

  defp student_for_scope(%{user: %User{id: id, institution_id: institution_id}})
       when not is_nil(id) and is_integer(institution_id) do
    with true <- has_role?(id, "student", institution_id),
         student when not is_nil(student) <-
           Repo.one(
             from student in "students",
               where:
                 student.user_id == ^id and student.institution_id == ^institution_id and
                   student.status == "active",
               select: %{
                 id: student.id,
                 institution_id: student.institution_id,
                 student_no: student.student_no,
                 first_name: student.first_name,
                 last_name: student.last_name
               }
           ) do
      {:ok, student}
    else
      false -> {:error, :unauthorized}
      nil -> {:error, :student_profile_not_found}
    end
  end

  defp student_for_scope(_scope), do: {:error, :unauthorized}

  defp academic_year_id(value, institution_id) do
    with {:ok, id} <- parse_id(value),
         year_id when not is_nil(year_id) <-
           Repo.one(
             from year in "academic_years",
               where: year.id == ^id and year.institution_id == ^institution_id,
               select: year.id
           ) do
      {:ok, year_id}
    else
      _ -> {:error, :invalid_academic_year}
    end
  end

  defp store_proof(student_id, temp_path, upload) do
    extension = Path.extname(upload.client_name) |> String.downcase()

    with {:ok, content_type} <- Map.fetch(@allowed_uploads, extension),
         true <- content_type == upload.client_type,
         {:ok, %{size: size_bytes}} <- File.stat(temp_path),
         true <- size_bytes > 0 and size_bytes <= 5_000_000,
         token <- Base.url_encode64(:crypto.strong_rand_bytes(18), padding: false),
         relative <- Path.join(["finance", to_string(student_id), token <> extension]),
         {:ok, absolute} <- safe_upload_path(relative),
         :ok <- File.mkdir_p(Path.dirname(absolute)),
         :ok <- File.cp(temp_path, absolute) do
      {:ok,
       %{
         path: relative,
         absolute_path: absolute,
         filename: Path.basename(upload.client_name),
         content_type: content_type,
         size_bytes: size_bytes
       }}
    else
      false -> {:error, :invalid_file}
      :error -> {:error, :invalid_file}
      {:error, reason} -> {:error, {:file_storage, reason}}
      _ -> {:error, :invalid_file}
    end
  end

  defp manageable_submission(%{level: :platform}, id) do
    Repo.one(
      from submission in FeeClearanceSubmission,
        where: submission.id == ^id,
        lock: "FOR UPDATE"
    )
  end

  defp manageable_submission(%{level: :institution, institution_id: institution_id}, id) do
    Repo.one(
      from submission in FeeClearanceSubmission,
        where: submission.id == ^id and submission.institution_id == ^institution_id,
        lock: "FOR UPDATE"
    )
  end

  defp can_access_submission?(scope, submission) do
    case finance_access(scope) do
      {:ok, %{level: :platform}} ->
        :ok

      {:ok, %{level: :institution, institution_id: institution_id}} ->
        if submission.institution_id == institution_id, do: :ok, else: {:error, :not_found}

      {:error, _} ->
        case student_for_scope(scope) do
          {:ok, %{id: student_id}} when student_id == submission.student_id -> :ok
          _ -> {:error, :not_found}
        end
    end
  end

  defp safe_upload_path(relative) do
    parts = Path.split(relative)
    root = Path.expand(Application.get_env(:htimp, :upload_dir, "priv/uploads"))
    path = Path.expand(relative, root)

    if Path.type(relative) == :relative and Enum.all?(parts, &(&1 not in [".", ".."])) and
         String.starts_with?(path, root <> "/") do
      {:ok, path}
    else
      {:error, :invalid_file_path}
    end
  end

  defp validate_review_note("rejected", note) do
    if String.trim(note) == "", do: {:error, :review_note_required}, else: :ok
  end

  defp validate_review_note(_status, _note), do: :ok

  defp parse_id(id) when is_integer(id) and id > 0, do: {:ok, id}

  defp parse_id(id) when is_binary(id) do
    case Integer.parse(id) do
      {parsed_id, ""} when parsed_id > 0 -> {:ok, parsed_id}
      _ -> {:error, :invalid_id}
    end
  end

  defp parse_id(_id), do: {:error, :invalid_id}

  defp has_role?(user_id, slug, institution_id) do
    query =
      from user_role in "user_roles",
        join: role in "roles",
        on: role.id == user_role.role_id,
        where: user_role.user_id == ^user_id and role.slug == ^slug,
        select: role.id,
        limit: 1

    query =
      if is_nil(institution_id) do
        where(query, [_user_role, role], is_nil(role.institution_id))
      else
        where(query, [_user_role, role], role.institution_id == ^institution_id)
      end

    Repo.one(query) != nil
  end
end

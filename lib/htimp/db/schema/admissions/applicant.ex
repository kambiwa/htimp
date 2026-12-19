defmodule Htimp.Admissions.Applicant do
  use Ecto.Schema
  import Ecto.Changeset

  schema "applications" do
    field :institution_id, :id
    field :academic_year_id, :id
    field :programme_id, :id
    field :user_id, :id
    field :reference_no, :string
    field :first_name, :string
    field :last_name, :string
    field :email, :string
    field :phone_no, :string
    field :nrc_no, :string
    field :date_of_birth, :date
    field :gender, :string
    field :address, :string
    field :qualifications, :map, default: %{}
    field :status, :string, default: "submitted"
    field :reviewed_by_id, :id
    field :reviewed_at, :utc_datetime
    field :submitted_at, :utc_datetime
    field :decision_notes, :string
    field :offer_response_token_hash, :binary
    field :offer_expires_at, :utc_datetime
    field :registration_token_hash, :binary
    field :registration_expires_at, :utc_datetime

    field :programme, :string, virtual: true
    field :reference, :string, virtual: true
    field :phone, :string, virtual: true
    field :nrc_number, :string, virtual: true
    field :school_name, :string, virtual: true
    field :exam_year, :integer, virtual: true
    field :results_summary, :string, virtual: true
    field :next_of_kin_name, :string, virtual: true
    field :next_of_kin_phone, :string, virtual: true
    field :council_reg_no, :string, virtual: true
    field :employer, :string, virtual: true
    field :declaration, :boolean, virtual: true
    field :documents, :map, virtual: true

    timestamps(type: :utc_datetime)
  end

  @doc false
  def changeset(applicant, attrs) do
    applicant
    |> cast(attrs, form_fields())
    |> validate_required([:first_name, :last_name, :email])
    |> validate_required([:institution_id, :programme_id, :reference_no])
  end

  def review_changeset(applicant, attrs) do
    applicant
    |> cast(attrs, [:status, :decision_notes, :academic_year_id])
    |> validate_required([:status])
    |> validate_inclusion(:status, review_statuses())
  end

  def statuses do
    ~w(submitted under_review more_info_needed offered accepted declined not_successful registered)
  end

  def review_statuses, do: ~w(submitted under_review more_info_needed offered not_successful)

  def step_changeset(applicant, attrs, step) when is_integer(step) do
    applicant
    |> cast(attrs, form_fields())
    |> validate_required(step_required_fields(step))
  end

  defp form_fields do
    [
      :first_name,
      :last_name,
      :email,
      :phone_no,
      :nrc_no,
      :date_of_birth,
      :gender,
      :address,
      :programme,
      :reference,
      :phone,
      :nrc_number,
      :school_name,
      :exam_year,
      :results_summary,
      :next_of_kin_name,
      :next_of_kin_phone,
      :council_reg_no,
      :employer,
      :declaration,
      :documents
    ]
  end

  defp step_required_fields(1), do: [:programme]
  defp step_required_fields(_step), do: [:first_name, :last_name, :email]

  def programme_name(programmes, id) do
    case Enum.find(programmes, &(&1.id == id)) do
      %{name: name} -> name
      nil -> "Not selected"
    end
  end
end

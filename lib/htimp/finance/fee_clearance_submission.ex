defmodule Htimp.Finance.FeeClearanceSubmission do
  use Ecto.Schema
  import Ecto.Changeset

  schema "fee_clearance_submissions" do
    field :institution_id, :id
    field :student_id, :id
    field :academic_year_id, :id
    field :period_type, :string
    field :period_label, :string
    field :proof_path, :string
    field :proof_filename, :string
    field :content_type, :string
    field :size_bytes, :integer
    field :status, :string, default: "pending"
    field :reviewed_by_id, :id
    field :reviewed_at, :utc_datetime
    field :review_note, :string

    timestamps(type: :utc_datetime)
  end

  def changeset(submission, attrs) do
    submission
    |> cast(attrs, [
      :institution_id,
      :student_id,
      :academic_year_id,
      :period_type,
      :period_label,
      :proof_path,
      :proof_filename,
      :content_type,
      :size_bytes
    ])
    |> update_change(:period_label, &String.trim/1)
    |> validate_required([
      :institution_id,
      :student_id,
      :academic_year_id,
      :period_type,
      :period_label,
      :proof_path,
      :proof_filename,
      :content_type,
      :size_bytes
    ])
    |> validate_inclusion(:period_type, ~w(year semester term partial))
    |> validate_length(:period_label, min: 1, max: 100)
    |> validate_number(:size_bytes, greater_than: 0, less_than_or_equal_to: 5_000_000)
    |> unique_constraint(
      [:student_id, :academic_year_id, :period_type, :period_label],
      name: :fee_clearance_active_period_index
    )
  end

  def review_changeset(submission, attrs) do
    submission
    |> cast(attrs, [:status, :reviewed_by_id, :reviewed_at, :review_note])
    |> validate_required([:status, :reviewed_by_id, :reviewed_at])
    |> validate_inclusion(:status, ["approved", "rejected"])
  end
end

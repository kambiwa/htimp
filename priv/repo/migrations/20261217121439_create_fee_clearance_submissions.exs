defmodule Htimp.Repo.Migrations.CreateFeeClearanceSubmissions do
  use Ecto.Migration

  def change do
    create table(:fee_clearance_submissions) do
      add :institution_id, references(:institutions, on_delete: :delete_all), null: false
      add :student_id, references(:students, on_delete: :delete_all), null: false
      add :academic_year_id, references(:academic_years, on_delete: :restrict), null: false
      add :period_type, :string, null: false
      add :period_label, :string, null: false
      add :proof_path, :string, null: false
      add :proof_filename, :string, null: false
      add :content_type, :string, null: false
      add :size_bytes, :bigint, null: false
      add :status, :string, default: "pending", null: false
      add :reviewed_by_id, references(:users, on_delete: :nilify_all)
      add :reviewed_at, :utc_datetime
      add :review_note, :text

      timestamps(type: :utc_datetime)
    end

    create index(:fee_clearance_submissions, [:institution_id, :status])
    create index(:fee_clearance_submissions, [:student_id])
    create index(:fee_clearance_submissions, [:academic_year_id])

    create unique_index(
             :fee_clearance_submissions,
             [:student_id, :academic_year_id, :period_type, :period_label],
             where: "status IN ('pending', 'approved')",
             name: :fee_clearance_active_period_index
           )
  end
end

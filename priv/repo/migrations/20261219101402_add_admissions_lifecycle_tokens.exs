defmodule Htimp.Repo.Migrations.AddAdmissionsLifecycleTokens do
  use Ecto.Migration

  def change do
    alter table(:applications) do
      add :offer_response_token_hash, :binary
      add :offer_expires_at, :utc_datetime
      add :registration_token_hash, :binary
      add :registration_expires_at, :utc_datetime
    end

    execute "CREATE SEQUENCE student_number_seq", "DROP SEQUENCE student_number_seq"
    create unique_index(:students, [:application_id], where: "application_id IS NOT NULL")
  end
end

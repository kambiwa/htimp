defmodule Htimp.Repo.Migrations.CreateHtimpCoreTables do
  use Ecto.Migration

  def change do
    execute "CREATE EXTENSION IF NOT EXISTS citext", ""

    # -------------------------------------------------------------------------
    # INSTITUTION (layout: @institution_name, @logo_path, footer, contact)
    # -------------------------------------------------------------------------
    create table(:institutions) do
      add :name, :string, null: false
      add :short_name, :string
      add :tagline, :string
      add :logo_path, :string
      add :email, :string
      add :phone, :string
      add :address, :text
      add :timezone, :string, default: "Africa/Lusaka", null: false
      add :settings, :map, default: %{}, null: false

      timestamps(type: :utc_datetime)
    end

    # -------------------------------------------------------------------------
    # USERS & AUTH (layout: current_scope.user, user_name, user_role, log-in/out)
    # -------------------------------------------------------------------------
    create table(:users) do
      add :institution_id, references(:institutions, on_delete: :nilify_all)
      add :email, :citext, null: false
      add :hashed_password, :string
      add :first_name, :string
      add :last_name, :string
      add :nrc_no, :string
      add :phone_no, :string
      add :status, :string, default: "active", null: false
      add :confirmed_at, :utc_datetime

      timestamps(type: :utc_datetime)
    end

    create unique_index(:users, [:email])
    create unique_index(:users, [:nrc_no])
    create index(:users, [:institution_id])

    create table(:users_tokens) do
      add :user_id, references(:users, on_delete: :delete_all), null: false
      add :token, :binary, null: false
      add :context, :string, null: false
      add :sent_to, :string
      add :authenticated_at, :utc_datetime

      timestamps(type: :utc_datetime, updated_at: false)
    end

    create index(:users_tokens, [:user_id])
    create unique_index(:users_tokens, [:context, :token])

    # Platform administration: roles / user management
    create table(:roles) do
      add :institution_id, references(:institutions, on_delete: :delete_all)
      add :name, :string, null: false
      add :slug, :string, null: false
      add :description, :text
      add :permissions, {:array, :string}, default: [], null: false

      timestamps(type: :utc_datetime)
    end

    create unique_index(:roles, [:institution_id, :slug])

    create table(:user_roles) do
      add :user_id, references(:users, on_delete: :delete_all), null: false
      add :role_id, references(:roles, on_delete: :delete_all), null: false

      timestamps(type: :utc_datetime, updated_at: false)
    end

    create unique_index(:user_roles, [:user_id, :role_id])
    create index(:user_roles, [:role_id])

    # Platform administration: audit logs ("access is monitored and audited")
    create table(:audit_logs) do
      add :institution_id, references(:institutions, on_delete: :nilify_all)
      add :user_id, references(:users, on_delete: :nilify_all)
      add :action, :string, null: false
      add :resource_type, :string
      add :resource_id, :bigint
      add :changes, :map, default: %{}, null: false
      add :ip_address, :string
      add :user_agent, :string

      timestamps(type: :utc_datetime, updated_at: false)
    end

    create index(:audit_logs, [:institution_id])
    create index(:audit_logs, [:user_id])
    create index(:audit_logs, [:resource_type, :resource_id])
    create index(:audit_logs, [:inserted_at])

    # -------------------------------------------------------------------------
    # STAFF (/admin/staff, departments)
    # -------------------------------------------------------------------------
    create table(:departments) do
      add :institution_id, references(:institutions, on_delete: :delete_all), null: false
      add :name, :string, null: false
      add :code, :string
      add :description, :text

      timestamps(type: :utc_datetime)
    end

    create unique_index(:departments, [:institution_id, :name])

    create table(:staff_members) do
      add :institution_id, references(:institutions, on_delete: :delete_all), null: false
      add :user_id, references(:users, on_delete: :nilify_all)
      add :department_id, references(:departments, on_delete: :nilify_all)
      add :staff_no, :string, null: false
      add :job_title, :string
      add :employment_type, :string
      add :registration_no, :string
      add :hired_on, :date
      add :status, :string, default: "active", null: false

      timestamps(type: :utc_datetime)
    end

    create unique_index(:staff_members, [:institution_id, :staff_no])
    create index(:staff_members, [:user_id])
    create index(:staff_members, [:department_id])

    # -------------------------------------------------------------------------
    # ACADEMICS (academic_years, programmes, courses)
    # -------------------------------------------------------------------------
    create table(:academic_years) do
      add :institution_id, references(:institutions, on_delete: :delete_all), null: false
      add :name, :string, null: false
      add :starts_on, :date, null: false
      add :ends_on, :date, null: false
      add :is_current, :boolean, default: false, null: false

      timestamps(type: :utc_datetime)
    end

    create unique_index(:academic_years, [:institution_id, :name])

    create table(:programmes) do
      add :institution_id, references(:institutions, on_delete: :delete_all), null: false
      add :department_id, references(:departments, on_delete: :nilify_all)
      add :name, :string, null: false
      add :code, :string, null: false
      add :level, :string
      add :duration_months, :integer
      add :description, :text
      add :entry_requirements, :text
      add :is_published, :boolean, default: false, null: false

      timestamps(type: :utc_datetime)
    end

    create unique_index(:programmes, [:institution_id, :code])

    create table(:courses) do
      add :programme_id, references(:programmes, on_delete: :delete_all), null: false
      add :lead_staff_id, references(:staff_members, on_delete: :nilify_all)
      add :name, :string, null: false
      add :code, :string, null: false
      add :year_level, :integer
      add :semester, :integer
      add :credit_hours, :integer
      add :is_clinical, :boolean, default: false, null: false

      timestamps(type: :utc_datetime)
    end

    create unique_index(:courses, [:programme_id, :code])

    # -------------------------------------------------------------------------
    # ADMISSIONS (applications)
    # -------------------------------------------------------------------------
    create table(:applications) do
      add :institution_id, references(:institutions, on_delete: :delete_all), null: false
      add :academic_year_id, references(:academic_years, on_delete: :nilify_all)
      add :programme_id, references(:programmes, on_delete: :nilify_all)
      add :user_id, references(:users, on_delete: :nilify_all)
      add :reference_no, :string, null: false
      add :first_name, :string, null: false
      add :last_name, :string, null: false
      add :email, :citext
      add :phone_no, :string
      add :nrc_no, :string
      add :date_of_birth, :date
      add :gender, :string
      add :address, :text
      add :qualifications, :map, default: %{}, null: false
      add :status, :string, default: "submitted", null: false
      add :reviewed_by_id, references(:users, on_delete: :nilify_all)
      add :reviewed_at, :utc_datetime
      add :decision_notes, :text
      add :submitted_at, :utc_datetime

      timestamps(type: :utc_datetime)
    end

    create unique_index(:applications, [:institution_id, :reference_no])
    create index(:applications, [:programme_id])
    create index(:applications, [:academic_year_id])
    create index(:applications, [:status])

    # -------------------------------------------------------------------------
    # STUDENTS, ENROLMENTS, ATTENDANCE
    # -------------------------------------------------------------------------
    create table(:students) do
      add :institution_id, references(:institutions, on_delete: :delete_all), null: false
      add :user_id, references(:users, on_delete: :nilify_all)
      add :application_id, references(:applications, on_delete: :nilify_all)
      add :student_no, :string, null: false
      add :first_name, :string, null: false
      add :last_name, :string, null: false
      add :date_of_birth, :date
      add :gender, :string
      add :nrc_no, :string
      add :phone_no, :string
      add :address, :text
      add :next_of_kin, :map, default: %{}, null: false
      add :status, :string, default: "active", null: false
      add :admitted_on, :date

      timestamps(type: :utc_datetime)
    end

    create unique_index(:students, [:institution_id, :student_no])
    create index(:students, [:user_id])
    create index(:students, [:status])

    create table(:enrolments) do
      add :student_id, references(:students, on_delete: :delete_all), null: false
      add :programme_id, references(:programmes, on_delete: :restrict), null: false
      add :academic_year_id, references(:academic_years, on_delete: :restrict), null: false
      add :year_level, :integer, default: 1, null: false
      add :status, :string, default: "enrolled", null: false
      add :enrolled_on, :date

      timestamps(type: :utc_datetime)
    end

    create unique_index(:enrolments, [:student_id, :programme_id, :academic_year_id])
    create index(:enrolments, [:programme_id])
    create index(:enrolments, [:academic_year_id])

    create table(:attendance_records) do
      add :enrolment_id, references(:enrolments, on_delete: :delete_all), null: false
      add :course_id, references(:courses, on_delete: :delete_all)
      add :recorded_by_id, references(:users, on_delete: :nilify_all)
      add :attended_on, :date, null: false
      add :status, :string, default: "present", null: false
      add :notes, :string

      timestamps(type: :utc_datetime)
    end

    create index(:attendance_records, [:enrolment_id])
    create index(:attendance_records, [:course_id, :attended_on])

    # -------------------------------------------------------------------------
    # ASSESSMENT & RESULTS
    # -------------------------------------------------------------------------
    create table(:assessments) do
      add :course_id, references(:courses, on_delete: :delete_all), null: false
      add :academic_year_id, references(:academic_years, on_delete: :restrict), null: false
      add :title, :string, null: false
      add :kind, :string, null: false
      add :weight_percent, :decimal, precision: 5, scale: 2
      add :max_score, :decimal, precision: 7, scale: 2, null: false
      add :pass_mark, :decimal, precision: 7, scale: 2
      add :held_on, :date
      add :is_published, :boolean, default: false, null: false

      timestamps(type: :utc_datetime)
    end

    create index(:assessments, [:course_id])
    create index(:assessments, [:academic_year_id])

    create table(:assessment_results) do
      add :assessment_id, references(:assessments, on_delete: :delete_all), null: false
      add :enrolment_id, references(:enrolments, on_delete: :delete_all), null: false
      add :score, :decimal, precision: 7, scale: 2
      add :grade, :string
      add :remarks, :string
      add :marked_by_id, references(:users, on_delete: :nilify_all)

      timestamps(type: :utc_datetime)
    end

    create unique_index(:assessment_results, [:assessment_id, :enrolment_id])
    create index(:assessment_results, [:enrolment_id])

    # -------------------------------------------------------------------------
    # CLINICAL TRAINING (facilities, rotations, placements)
    # -------------------------------------------------------------------------
    create table(:clinical_facilities) do
      add :institution_id, references(:institutions, on_delete: :delete_all), null: false
      add :name, :string, null: false
      add :facility_type, :string
      add :district, :string
      add :province, :string
      add :address, :text
      add :contact_person, :string
      add :contact_phone, :string
      add :capacity, :integer
      add :is_active, :boolean, default: true, null: false

      timestamps(type: :utc_datetime)
    end

    create unique_index(:clinical_facilities, [:institution_id, :name])

    create table(:clinical_rotations) do
      add :institution_id, references(:institutions, on_delete: :delete_all), null: false
      add :academic_year_id, references(:academic_years, on_delete: :restrict), null: false
      add :programme_id, references(:programmes, on_delete: :restrict), null: false
      add :name, :string, null: false
      add :speciality, :string
      add :starts_on, :date, null: false
      add :ends_on, :date, null: false

      timestamps(type: :utc_datetime)
    end

    create index(:clinical_rotations, [:academic_year_id])
    create index(:clinical_rotations, [:programme_id])

    create table(:clinical_placements) do
      add :rotation_id, references(:clinical_rotations, on_delete: :delete_all), null: false
      add :facility_id, references(:clinical_facilities, on_delete: :restrict), null: false
      add :enrolment_id, references(:enrolments, on_delete: :delete_all), null: false
      add :supervisor_staff_id, references(:staff_members, on_delete: :nilify_all)
      add :status, :string, default: "scheduled", null: false
      add :hours_completed, :decimal, precision: 7, scale: 2, default: 0, null: false
      add :evaluation, :text

      timestamps(type: :utc_datetime)
    end

    create unique_index(:clinical_placements, [:rotation_id, :enrolment_id])
    create index(:clinical_placements, [:facility_id])
    create index(:clinical_placements, [:enrolment_id])

    # -------------------------------------------------------------------------
    # COMPETENCIES & CLINICAL LOGBOOKS
    # -------------------------------------------------------------------------
    create table(:competencies) do
      add :programme_id, references(:programmes, on_delete: :delete_all), null: false
      add :code, :string, null: false
      add :title, :string, null: false
      add :description, :text
      add :category, :string
      add :required_repetitions, :integer, default: 1, null: false

      timestamps(type: :utc_datetime)
    end

    create unique_index(:competencies, [:programme_id, :code])

    create table(:logbook_entries) do
      add :enrolment_id, references(:enrolments, on_delete: :delete_all), null: false
      add :competency_id, references(:competencies, on_delete: :restrict), null: false
      add :placement_id, references(:clinical_placements, on_delete: :nilify_all)
      add :performed_on, :date, null: false
      add :description, :text
      add :status, :string, default: "pending", null: false
      add :assessor_id, references(:users, on_delete: :nilify_all)
      add :assessed_at, :utc_datetime
      add :assessor_comments, :text

      timestamps(type: :utc_datetime)
    end

    create index(:logbook_entries, [:enrolment_id])
    create index(:logbook_entries, [:competency_id])
    create index(:logbook_entries, [:placement_id])

    # -------------------------------------------------------------------------
    # PROGRESSION
    # -------------------------------------------------------------------------
    create table(:progression_records) do
      add :enrolment_id, references(:enrolments, on_delete: :delete_all), null: false
      add :academic_year_id, references(:academic_years, on_delete: :restrict), null: false
      add :from_year_level, :integer, null: false
      add :to_year_level, :integer
      add :decision, :string, null: false
      add :decided_by_id, references(:users, on_delete: :nilify_all)
      add :decided_at, :utc_datetime
      add :notes, :text

      timestamps(type: :utc_datetime)
    end

    create index(:progression_records, [:enrolment_id])
    create index(:progression_records, [:academic_year_id])

    # -------------------------------------------------------------------------
    # FINANCE (fees, invoices, payments)
    # -------------------------------------------------------------------------
    create table(:fee_structures) do
      add :institution_id, references(:institutions, on_delete: :delete_all), null: false
      add :programme_id, references(:programmes, on_delete: :delete_all)
      add :academic_year_id, references(:academic_years, on_delete: :restrict), null: false
      add :name, :string, null: false
      add :year_level, :integer
      add :amount, :decimal, precision: 12, scale: 2, null: false
      add :currency, :string, default: "ZMW", null: false

      timestamps(type: :utc_datetime)
    end

    create index(:fee_structures, [:programme_id])
    create index(:fee_structures, [:academic_year_id])

    create table(:invoices) do
      add :institution_id, references(:institutions, on_delete: :delete_all), null: false
      add :student_id, references(:students, on_delete: :restrict), null: false
      add :fee_structure_id, references(:fee_structures, on_delete: :nilify_all)
      add :invoice_no, :string, null: false
      add :description, :string
      add :amount, :decimal, precision: 12, scale: 2, null: false
      add :currency, :string, default: "ZMW", null: false
      add :due_on, :date
      add :status, :string, default: "unpaid", null: false

      timestamps(type: :utc_datetime)
    end

    create unique_index(:invoices, [:institution_id, :invoice_no])
    create index(:invoices, [:student_id])
    create index(:invoices, [:status])

    create table(:payments) do
      add :invoice_id, references(:invoices, on_delete: :restrict), null: false
      add :received_by_id, references(:users, on_delete: :nilify_all)
      add :amount, :decimal, precision: 12, scale: 2, null: false
      add :method, :string, null: false
      add :reference, :string
      add :paid_at, :utc_datetime, null: false

      timestamps(type: :utc_datetime)
    end

    create index(:payments, [:invoice_id])
    create unique_index(:payments, [:method, :reference], where: "reference IS NOT NULL")

    # -------------------------------------------------------------------------
    # DOCUMENTS & TEMPLATES
    # -------------------------------------------------------------------------
    create table(:document_templates) do
      add :institution_id, references(:institutions, on_delete: :delete_all), null: false
      add :name, :string, null: false
      add :kind, :string, null: false
      add :body, :text
      add :is_active, :boolean, default: true, null: false

      timestamps(type: :utc_datetime)
    end

    create index(:document_templates, [:institution_id])

    create table(:documents) do
      add :institution_id, references(:institutions, on_delete: :delete_all), null: false
      add :template_id, references(:document_templates, on_delete: :nilify_all)
      add :uploaded_by_id, references(:users, on_delete: :nilify_all)
      add :owner_type, :string
      add :owner_id, :bigint
      add :title, :string, null: false
      add :kind, :string
      add :file_path, :string, null: false
      add :content_type, :string
      add :size_bytes, :bigint

      timestamps(type: :utc_datetime)
    end

    create index(:documents, [:institution_id])
    create index(:documents, [:owner_type, :owner_id])

    # -------------------------------------------------------------------------
    # PUBLIC WEBSITE (news & announcements)
    # -------------------------------------------------------------------------
    create table(:news_posts) do
      add :institution_id, references(:institutions, on_delete: :delete_all), null: false
      add :author_id, references(:users, on_delete: :nilify_all)
      add :title, :string, null: false
      add :slug, :string, null: false
      add :summary, :text
      add :body, :text
      add :is_published, :boolean, default: false, null: false
      add :published_at, :utc_datetime

      timestamps(type: :utc_datetime)
    end

    create unique_index(:news_posts, [:institution_id, :slug])
  end
end

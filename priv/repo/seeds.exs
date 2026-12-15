# mix run priv/repo/seeds.exs
# Idempotent: records are looked up first, so re-running won't duplicate them.

alias Htimp.Repo
alias Htimp.Schema.Programme

defmodule Seed do
  @moduledoc false
  import Ecto.Query

  # Returns the id of the row in `table` matching `match`, inserting `attrs` if none exists.
  def get_or_insert(table, match, attrs) do
    case Repo.one(from r in table, where: ^match, select: r.id, limit: 1) do
      nil ->
        now = DateTime.utc_now() |> DateTime.truncate(:second)
        row = Map.merge(attrs, %{inserted_at: now, updated_at: now})
        {1, [%{id: id}]} = Repo.insert_all(table, [row], returning: [:id])
        id

      id ->
        id
    end
  end

  def upsert_role(institution_id, attrs) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    role_attrs =
      Map.merge(attrs, %{
        institution_id: institution_id,
        inserted_at: now,
        updated_at: now
      })

    role_query =
      from r in "roles",
        where: r.slug == ^attrs.slug

    role_query =
      if is_nil(institution_id) do
        where(role_query, [r], is_nil(r.institution_id))
      else
        where(role_query, [r], r.institution_id == ^institution_id)
      end

    case Repo.one(from r in role_query, select: r.id, limit: 1) do
      nil ->
        {1, [%{id: id}]} = Repo.insert_all("roles", [role_attrs], returning: [:id])
        id

      id ->
        update_attrs =
          role_attrs
          |> Map.drop([:inserted_at, :institution_id, :slug])
          |> Map.to_list()

        Repo.update_all(from(r in "roles", where: r.id == ^id), set: update_attrs)
        id
    end
  end

  def upsert_user(attrs) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)
    password = Map.fetch!(attrs, :password)

    user_attrs =
      attrs
      |> Map.delete(:password)
      |> Map.merge(%{
        hashed_password: Bcrypt.hash_pwd_salt(password),
        status: "active",
        confirmed_at: now,
        inserted_at: now,
        updated_at: now
      })

    case Repo.one(from u in "users", where: u.email == ^attrs.email, select: u.id, limit: 1) do
      nil ->
        {1, [%{id: id}]} = Repo.insert_all("users", [user_attrs], returning: [:id])
        id

      id ->
        update_attrs =
          user_attrs
          |> Map.drop([:inserted_at, :email])
          |> Map.to_list()

        Repo.update_all(from(u in "users", where: u.id == ^id), set: update_attrs)
        id
    end
  end

  def assign_role(user_id, role_id) do
    case Repo.one(
           from ur in "user_roles",
             where: ur.user_id == ^user_id and ur.role_id == ^role_id,
             select: ur.user_id,
             limit: 1
         ) do
      nil ->
        now = DateTime.utc_now() |> DateTime.truncate(:second)

        Repo.insert_all("user_roles", [
          %{user_id: user_id, role_id: role_id, inserted_at: now}
        ])

      _user_id ->
        :ok
    end
  end
end

seed_password = "user@htimp.com"

unless byte_size(seed_password) >= 10 and byte_size(seed_password) <= 72 do
  raise "Seed password must be between 10 and 72 bytes."
end

institution_id =
  Seed.get_or_insert("institutions", [name: "HTIMP Training Institute"], %{
    name: "HTIMP Training Institute",
    short_name: "HTIMP",
    tagline: "Training the next generation of health professionals",
    email: "admissions@example.com",
    phone: "+260 000 000 000",
    address: "Lusaka, Zambia"
  })

nursing_id =
  Seed.get_or_insert(
    "departments",
    [institution_id: institution_id, name: "Nursing and Midwifery"],
    %{
      institution_id: institution_id,
      name: "Nursing and Midwifery",
      code: "NUR",
      description: "Diploma and upgrading programmes in nursing."
    }
  )

Seed.get_or_insert(
  "academic_years",
  [institution_id: institution_id, name: "2027"],
  %{
    institution_id: institution_id,
    name: "2027",
    starts_on: ~D[2027-01-01],
    ends_on: ~D[2027-12-31],
    is_current: true
  }
)

programmes = [
  %{
    code: "diploma",
    name: "Diploma Programme",
    level: "diploma",
    duration_months: 36,
    description: "The full-time diploma route for school leavers.",
    entry_requirements:
      "Grade 12 certificate or statement of results. Minimum subject grades are set by the college; contact admissions to confirm them.",
    is_published: true
  },
  %{
    # The form checks for this exact code, which shows the council registration fields.
    code: "abridged",
    name: "Abridged Programme (Upgrading)",
    level: "upgrading",
    duration_months: 18,
    description: "The upgrading route for applicants who are already registered practitioners.",
    entry_requirements:
      "Grade 12 certificate or statement of results, plus a valid council registration certificate.",
    is_published: true
  }
]

for attrs <- programmes do
  attrs = Map.merge(attrs, %{institution_id: institution_id, department_id: nursing_id})

  case Repo.get_by(Programme, institution_id: institution_id, code: attrs.code) do
    nil -> Repo.insert!(struct(Programme, attrs))
    existing -> existing |> Ecto.Changeset.change(attrs) |> Repo.update!()
  end
end

roles = [
  {nil,
   %{
     slug: "super_admin",
     name: "Super administrator",
     description: "Platform-wide administration.",
     permissions: ["*"]
   }},
  {institution_id,
   %{
     slug: "admin",
     name: "Institution administrator",
     description: "Manages users, roles, academics, admissions and institution settings.",
     permissions: [
       "users:manage",
       "roles:manage",
       "audit_logs:read",
       "academics:manage",
       "admissions:manage",
       "students:manage",
       "finance:manage",
       "clinical:manage"
     ]
   }},
  {institution_id,
   %{
     slug: "registry",
     name: "Registry officer",
     description: "Manages student records and registration.",
     permissions: ["students:read", "students:manage", "admissions:read"]
   }},
  {institution_id,
   %{
     slug: "lecturer",
     name: "Lecturer",
     description: "Manages courses, attendance and assessments.",
     permissions: ["courses:read", "students:read", "attendance:manage", "assessments:manage"]
   }},
  {institution_id,
   %{
     slug: "student",
     name: "Student",
     description: "Views courses, results and personal records.",
     permissions: ["profile:read", "courses:read", "results:read"]
   }},
  {institution_id,
   %{
     slug: "admissions_officer",
     name: "Admissions officer",
     description: "Reviews and manages applications.",
     permissions: ["admissions:read", "admissions:manage"]
   }},
  {institution_id,
   %{
     slug: "finance_officer",
     name: "Finance officer",
     description: "Manages fees, invoices and payments.",
     permissions: ["finance:read", "finance:manage"]
   }},
  {institution_id,
   %{
     slug: "clinical_supervisor",
     name: "Clinical supervisor",
     description: "Manages clinical placements and student logbooks.",
     permissions: ["clinical:read", "clinical:manage", "students:read"]
   }}
]

role_ids =
  Map.new(roles, fn {scope_id, attrs} ->
    {attrs.slug, Seed.upsert_role(scope_id, attrs)}
  end)

users = [
  %{
    email: "superadmin@htimp.example.test",
    first_name: "System",
    last_name: "Administrator",
    institution_id: nil,
    role: "super_admin",
    profile: :none
  },
  %{
    email: "admin@htimp.example.test",
    first_name: "Institution",
    last_name: "Administrator",
    institution_id: institution_id,
    role: "admin",
    profile: {:staff, "HTIMP-STAFF-001", "Institution Administrator"}
  },
  %{
    email: "registry@htimp.example.test",
    first_name: "Demo",
    last_name: "Registry Officer",
    institution_id: institution_id,
    role: "registry",
    profile: {:staff, "HTIMP-STAFF-002", "Registry Officer"}
  },
  %{
    email: "lecturer@htimp.example.test",
    first_name: "Demo",
    last_name: "Lecturer",
    institution_id: institution_id,
    role: "lecturer",
    profile: {:staff, "HTIMP-STAFF-003", "Lecturer"}
  },
  %{
    email: "student@htimp.example.test",
    first_name: "Demo",
    last_name: "Student",
    institution_id: institution_id,
    role: "student",
    profile: {:student, "HTIMP-STU-2027-001"}
  },
  %{
    email: "admissions@htimp.example.test",
    first_name: "Demo",
    last_name: "Admissions Officer",
    institution_id: institution_id,
    role: "admissions_officer",
    profile: {:staff, "HTIMP-STAFF-004", "Admissions Officer"}
  },
  %{
    email: "finance@htimp.example.test",
    first_name: "Demo",
    last_name: "Finance Officer",
    institution_id: institution_id,
    role: "finance_officer",
    profile: {:staff, "HTIMP-STAFF-005", "Finance Officer"}
  },
  %{
    email: "clinical@htimp.example.test",
    first_name: "Demo",
    last_name: "Clinical Supervisor",
    institution_id: institution_id,
    role: "clinical_supervisor",
    profile: {:staff, "HTIMP-STAFF-006", "Clinical Supervisor"}
  }
]

for user <- users do
  user_id =
    Seed.upsert_user(%{
      email: user.email,
      first_name: user.first_name,
      last_name: user.last_name,
      institution_id: user.institution_id,
      password: seed_password
    })

  Seed.assign_role(user_id, Map.fetch!(role_ids, user.role))

  case user.profile do
    {:student, student_no} ->
      Seed.get_or_insert(
        "students",
        [institution_id: institution_id, student_no: student_no],
        %{
          institution_id: institution_id,
          user_id: user_id,
          student_no: student_no,
          first_name: user.first_name,
          last_name: user.last_name,
          status: "active",
          admitted_on: ~D[2027-01-01]
        }
      )

    {:staff, staff_no, job_title} ->
      Seed.get_or_insert(
        "staff_members",
        [institution_id: institution_id, staff_no: staff_no],
        %{
          institution_id: institution_id,
          user_id: user_id,
          department_id: nursing_id,
          staff_no: staff_no,
          job_title: job_title,
          employment_type: "full_time",
          hired_on: ~D[2026-01-01],
          status: "active"
        }
      )

    :none ->
      :ok
  end
end

IO.puts(
  "Seeded institution data, #{length(programmes)} programmes, #{length(roles)} roles, " <>
    "#{length(users)} users and linked student/staff profiles."
)

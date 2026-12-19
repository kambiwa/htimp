defmodule HtimpWeb.Admin.StudentsTest do
  use HtimpWeb.ConnCase, async: false

  import Phoenix.LiveViewTest
  import Htimp.AccountsFixtures

  alias Htimp.Accounts
  alias Htimp.Repo

  setup %{conn: conn} do
    institution_id = insert_row("institutions", %{name: "Student records test"})
    role_id = insert_row("roles", role_attrs(institution_id, "registry", ["students:read"]))

    {:ok, admin} =
      Accounts.register_user(
        valid_user_attributes(
          email: "registry-#{System.unique_integer([:positive])}@example.test",
          password: valid_user_password()
        )
      )

    admin =
      admin
      |> Ecto.Changeset.change(institution_id: institution_id)
      |> Repo.update!()

    Repo.insert_all("user_roles", [
      %{user_id: admin.id, role_id: role_id, inserted_at: DateTime.utc_now(:second)}
    ])

    {:ok, no_access_user} =
      Accounts.register_user(
        valid_user_attributes(
          email: "viewer-#{System.unique_integer([:positive])}@example.test",
          password: valid_user_password()
        )
      )

    no_access_user =
      no_access_user
      |> Ecto.Changeset.change(institution_id: institution_id)
      |> Repo.update!()

    platform_role_id = insert_row("roles", role_attrs(nil, "super_admin", ["*"]))

    {:ok, platform_admin} =
      Accounts.register_user(
        valid_user_attributes(
          email: "platform-#{System.unique_integer([:positive])}@example.test",
          password: valid_user_password()
        )
      )

    Repo.insert_all("user_roles", [
      %{
        user_id: platform_admin.id,
        role_id: platform_role_id,
        inserted_at: DateTime.utc_now(:second)
      }
    ])

    year_2026 =
      insert_row("academic_years", %{
        institution_id: institution_id,
        name: "2026",
        starts_on: ~D[2026-01-01],
        ends_on: ~D[2026-12-31],
        is_current: false
      })

    year_2027 =
      insert_row("academic_years", %{
        institution_id: institution_id,
        name: "2027",
        starts_on: ~D[2027-01-01],
        ends_on: ~D[2027-12-31],
        is_current: true
      })

    programme_a =
      insert_row("programmes", %{
        institution_id: institution_id,
        name: "Nursing Diploma",
        code: "NUR"
      })

    programme_b =
      insert_row("programmes", %{
        institution_id: institution_id,
        name: "Midwifery Diploma",
        code: "MID"
      })

    course_a =
      insert_row("courses", %{
        programme_id: programme_a,
        name: "Foundations of Nursing",
        code: "NUR101",
        year_level: 1
      })

    insert_row("courses", %{
      programme_id: programme_b,
      name: "Midwifery Practice",
      code: "MID101"
    })

    student_a = insert_student(institution_id, "STU-001", "Amina", "Phiri", "active")
    student_b = insert_student(institution_id, "STU-002", "Bwalya", "Zulu", "inactive")
    student_c = insert_student(institution_id, "STU-003", "Chanda", "Moyo", "active")
    student_d = insert_student(institution_id, "STU-004", "Doreen", "Tembo", "active")

    insert_enrolment(student_a, programme_a, year_2027)
    insert_enrolment(student_b, programme_a, year_2026)
    insert_enrolment(student_c, programme_b, year_2027)
    insert_enrolment(student_d, programme_a, year_2027, 2)

    %{
      conn: conn,
      institution_id: institution_id,
      admin: admin,
      no_access_user: no_access_user,
      platform_admin: platform_admin,
      year_2027: year_2027,
      programme_a: programme_a,
      course_a: course_a,
      student_a: student_a,
      student_b: student_b,
      student_c: student_c,
      student_d: student_d
    }
  end

  test "renders scoped student records and four summary cards", %{
    conn: conn,
    admin: admin,
    student_a: student_a,
    student_b: student_b,
    student_c: student_c,
    student_d: student_d
  } do
    {:ok, view, _html} =
      conn
      |> log_in_user(admin)
      |> live(~p"/admin/students")

    assert has_element?(view, "#student-records")
    assert has_element?(view, "#student-filter-form")
    assert has_element?(view, "#total-students", "4")
    assert has_element?(view, "#active-students", "3")
    assert has_element?(view, "#enrolled-students", "4")
    assert has_element?(view, "#represented-programmes", "2")
    assert has_element?(view, "#students-list [id='students-#{student_a}']")
    assert has_element?(view, "#students-list [id='students-#{student_b}']")
    assert has_element?(view, "#students-list [id='students-#{student_c}']")
    assert has_element?(view, "#students-list [id='students-#{student_d}']")

    assert has_element?(
             view,
             "nav[aria-label='Portal navigation'] a[href='/admin/students'][aria-current='page']"
           )
  end

  test "filters students by academic year, programme, and course", %{
    conn: conn,
    admin: admin,
    year_2027: year_2027,
    programme_a: programme_a,
    course_a: course_a,
    student_a: student_a,
    student_b: student_b,
    student_c: student_c,
    student_d: student_d
  } do
    {:ok, view, _html} =
      conn
      |> log_in_user(admin)
      |> live(~p"/admin/students")

    view
    |> form("#student-filter-form", filter: %{"programme_id" => to_string(programme_a)})
    |> render_change()

    view
    |> form("#student-filter-form",
      filter: %{
        "academic_year_id" => to_string(year_2027),
        "programme_id" => to_string(programme_a),
        "course_id" => to_string(course_a)
      }
    )
    |> render_change()

    assert has_element?(view, "#total-students", "1")
    assert has_element?(view, "#active-students", "1")
    assert has_element?(view, "#enrolled-students", "1")
    assert has_element?(view, "#represented-programmes", "1")
    assert has_element?(view, "#students-list [id='students-#{student_a}']")
    refute has_element?(view, "#students-list [id='students-#{student_b}']")
    refute has_element?(view, "#students-list [id='students-#{student_c}']")
    refute has_element?(view, "#students-list [id='students-#{student_d}']")
  end

  test "denies student-record access without the relevant permission", %{
    conn: conn,
    no_access_user: user
  } do
    assert {:error, {:redirect, %{to: "/"}}} =
             conn
             |> log_in_user(user)
             |> live(~p"/admin/students")
  end

  test "allows a platform administrator without an institution to view student records", %{
    conn: conn,
    platform_admin: platform_admin
  } do
    {:ok, view, _html} =
      conn
      |> log_in_user(platform_admin)
      |> live(~p"/admin/students")

    assert has_element?(view, "#student-records")
    assert has_element?(view, "#total-students")
  end

  defp insert_student(institution_id, student_no, first_name, last_name, status) do
    insert_row("students", %{
      institution_id: institution_id,
      student_no: student_no,
      first_name: first_name,
      last_name: last_name,
      status: status
    })
  end

  defp insert_enrolment(student_id, programme_id, academic_year_id, year_level \\ 1) do
    insert_row("enrolments", %{
      student_id: student_id,
      programme_id: programme_id,
      academic_year_id: academic_year_id,
      year_level: year_level,
      status: "enrolled"
    })
  end

  defp insert_row(table, attrs) do
    now = DateTime.utc_now(:second)

    {1, [%{id: id}]} =
      Repo.insert_all(table, [Map.merge(attrs, %{inserted_at: now, updated_at: now})],
        returning: [:id]
      )

    id
  end

  defp role_attrs(institution_id, slug, permissions) do
    %{
      institution_id: institution_id,
      name: "Registry",
      slug: slug,
      description: "Test role",
      permissions: permissions,
      inserted_at: DateTime.utc_now(:second),
      updated_at: DateTime.utc_now(:second)
    }
  end
end

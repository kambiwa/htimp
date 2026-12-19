defmodule HtimpWeb.FinanceWorkflowTest do
  use HtimpWeb.ConnCase, async: false

  import Ecto.Query
  import Phoenix.LiveViewTest
  import Htimp.AccountsFixtures, only: [unique_user_email: 0]

  alias Htimp.Accounts
  alias Htimp.Accounts.Scope
  alias Htimp.Finance
  alias Htimp.Finance.FeeClearanceSubmission
  alias Htimp.Repo

  @fixture_password "a valid password"

  setup %{conn: conn} do
    upload_dir =
      Path.join(System.tmp_dir!(), "htimp-finance-#{System.unique_integer([:positive])}")

    previous_upload_dir = Application.get_env(:htimp, :upload_dir)
    Application.put_env(:htimp, :upload_dir, upload_dir)

    on_exit(fn ->
      File.rm_rf(upload_dir)

      if previous_upload_dir do
        Application.put_env(:htimp, :upload_dir, previous_upload_dir)
      else
        Application.delete_env(:htimp, :upload_dir)
      end
    end)

    {institution_id, year_id} = institution_fixture()
    {student, student_id} = user_and_student_fixture(institution_id)
    finance_user = user_with_role_fixture(institution_id, "finance_officer")

    %{
      conn: conn,
      institution_id: institution_id,
      year_id: year_id,
      student: student,
      student_id: student_id,
      student_scope: Scope.for_user(student),
      finance_user: finance_user,
      finance_scope: Scope.for_user(finance_user)
    }
  end

  test "student submits proof for a named fee period and sees the request", %{
    conn: conn,
    student: student,
    year_id: year_id
  } do
    {:ok, view, _html} =
      conn
      |> log_in_user(student)
      |> live(~p"/student/finance")

    assert has_element?(
             view,
             "nav[aria-label='Student navigation'] a[href='/student/finance'][aria-current='page']"
           )

    assert has_element?(view, "nav[aria-label='Student navigation'] a[href='/student/dashboard']")

    assert has_element?(view, "nav[aria-label='Student navigation'] a[href='/student/academics']")
    assert has_element?(view, "nav[aria-label='Student navigation'] a[href='/student/resources']")

    assert has_element?(
             view,
             "nav[aria-label='Student navigation'] a[href='/student/Announcements']"
           )

    assert has_element?(view, "nav[aria-label='Student navigation'] a[href='/users/settings']")

    upload =
      file_input(view, "#fee-proof-form", :proof, [
        %{name: "semester-1.pdf", type: "application/pdf", content: "%PDF-1.4 test proof"}
      ])

    render_upload(upload, "semester-1.pdf")

    view
    |> form("#fee-proof-form",
      proof: %{
        "academic_year_id" => Integer.to_string(year_id),
        "period_type" => "semester",
        "period_label" => "Semester 1"
      }
    )
    |> render_submit()

    assert has_element?(view, "#student-fee-submissions", "Semester 1")

    assert Repo.one!(from submission in FeeClearanceSubmission, select: submission.status) ==
             "pending"
  end

  test "student dashboard uses the student layout and shows linked student status", %{
    conn: conn,
    student: student
  } do
    {:ok, view, _html} =
      conn
      |> log_in_user(student)
      |> live(~p"/student/dashboard")

    assert has_element?(view, "#student-dashboard")
    assert has_element?(view, "#student-dashboard-number")
    assert has_element?(view, "#student-dashboard-submissions")

    assert has_element?(
             view,
             "nav[aria-label='Student navigation'] a[href='/student/dashboard'][aria-current='page']"
           )
  end

  test "student account settings render within the student portal layout", %{
    conn: conn,
    student: student
  } do
    {:ok, view, _html} =
      conn
      |> log_in_user(student)
      |> live(~p"/users/settings")

    assert has_element?(view, "#account-settings")
    assert has_element?(view, "nav[aria-label='Student navigation']")

    assert has_element?(
             view,
             "nav[aria-label='Student navigation'] a[href='/users/settings'][aria-current='page']"
           )
  end

  test "successful student login lands on the student dashboard", %{conn: conn, student: student} do
    conn =
      post(conn, ~p"/users/log-in", %{
        "user" => %{"email" => student.email, "password" => @fixture_password}
      })

    assert redirected_to(conn) == ~p"/student/dashboard"
  end

  test "successful staff login continues to land on the admin dashboard", %{
    conn: conn,
    finance_user: finance_user
  } do
    conn =
      post(conn, ~p"/users/log-in", %{
        "user" => %{"email" => finance_user.email, "password" => @fixture_password}
      })

    assert redirected_to(conn) == ~p"/admin/dashboard"
  end

  test "student portal placeholder sections share the navigation and settings route", %{
    conn: conn,
    student: student
  } do
    {:ok, view, _html} =
      conn
      |> log_in_user(student)
      |> live(~p"/student/academics")

    assert has_element?(view, "#student-academics")
    assert has_element?(view, "a[href='/student/academics'][aria-current='page']")
    assert has_element?(view, "a[href='/student/Announcements']")

    {:ok, settings_view, _html} =
      conn
      |> log_in_user(student)
      |> live(~p"/student/settings")

    assert has_element?(settings_view, "#student-settings")
    assert has_element?(settings_view, "#open-account-settings")

    {:ok, announcement_view, _html} =
      conn
      |> log_in_user(student)
      |> live(~p"/student/Announcements")

    assert has_element?(announcement_view, "#student-announcements")
  end

  test "finance officer can approve proof and clear the selected period", %{
    conn: conn,
    student_scope: student_scope,
    finance_user: finance_user,
    finance_scope: finance_scope,
    institution_id: institution_id,
    year_id: year_id,
    student_id: student_id
  } do
    submission = submission_fixture(student_scope, institution_id, year_id, student_id)

    {:ok, view, _html} =
      conn
      |> log_in_user(finance_user)
      |> live(~p"/admin/finance")

    assert has_element?(view, "#finance-review-form-#{submission.id}")
    assert has_element?(view, "#finance-submissions", "Semester 1")

    view
    |> form("#finance-review-form-#{submission.id}")
    |> render_submit(%{
      "review" => %{
        "id" => to_string(submission.id),
        "status" => "approved",
        "review_note" => ""
      }
    })

    assert has_element?(view, "#no-finance-submissions")
    assert Repo.get!(FeeClearanceSubmission, submission.id).status == "approved"
    assert {:ok, [%{status: "approved"}]} = Finance.list_submissions(finance_scope, "approved")
    assert Repo.aggregate("payments", :count, :id) == 0
  end

  test "declining requires a reason and allows the student to submit again", %{
    student_scope: student_scope,
    finance_scope: finance_scope,
    institution_id: institution_id,
    year_id: year_id,
    student_id: student_id
  } do
    submission = submission_fixture(student_scope, institution_id, year_id, student_id)

    assert {:error, :review_note_required} =
             Finance.review_submission(finance_scope, submission.id, "rejected", " ")

    assert {:ok, rejected} =
             Finance.review_submission(
               finance_scope,
               submission.id,
               "rejected",
               "Upload a clearer receipt."
             )

    assert rejected.status == "rejected"

    replacement = submission_fixture(student_scope, institution_id, year_id, student_id)
    assert replacement.status == "pending"
  end

  test "finance review rejects users without a finance role", %{conn: conn, student: student} do
    assert {:error, {:redirect, %{to: "/"}}} =
             conn
             |> log_in_user(student)
             |> live(~p"/admin/finance")
  end

  test "student proof downloads are limited to that student's submissions", %{
    conn: conn,
    student: student,
    student_scope: student_scope,
    institution_id: institution_id,
    year_id: year_id,
    student_id: student_id
  } do
    submission = submission_fixture(student_scope, institution_id, year_id, student_id)

    conn =
      conn
      |> log_in_user(student)
      |> get(~p"/finance/proofs/#{submission.id}")

    assert conn.status == 200
    assert conn.resp_body == "%PDF-1.4 test proof"
  end

  test "finance users and students cannot access submissions from another institution", %{
    finance_scope: finance_scope,
    student_scope: student_scope
  } do
    {other_institution_id, other_year_id} = institution_fixture()
    {other_student, other_student_id} = user_and_student_fixture(other_institution_id)

    submission =
      submission_fixture(
        Scope.for_user(other_student),
        other_institution_id,
        other_year_id,
        other_student_id
      )

    assert {:ok, []} = Finance.list_submissions(finance_scope)

    assert {:error, :not_found} =
             Finance.review_submission(finance_scope, submission.id, "approved", "")

    assert {:error, :not_found} = Finance.get_proof(student_scope, submission.id)
  end

  defp institution_fixture do
    now = DateTime.utc_now(:second)

    {1, [%{id: institution_id}]} =
      Repo.insert_all(
        "institutions",
        [
          %{
            name: "Finance test #{System.unique_integer([:positive])}",
            inserted_at: now,
            updated_at: now
          }
        ],
        returning: [:id]
      )

    {1, [%{id: year_id}]} =
      Repo.insert_all(
        "academic_years",
        [
          %{
            institution_id: institution_id,
            name: "2027",
            starts_on: ~D[2027-01-01],
            ends_on: ~D[2027-12-31],
            is_current: true,
            inserted_at: now,
            updated_at: now
          }
        ],
        returning: [:id]
      )

    {institution_id, year_id}
  end

  defp user_and_student_fixture(institution_id) do
    user = user_with_role_fixture(institution_id, "student")
    now = DateTime.utc_now(:second)

    {1, [%{id: student_id}]} =
      Repo.insert_all(
        "students",
        [
          %{
            institution_id: institution_id,
            user_id: user.id,
            student_no: "STU-#{System.unique_integer([:positive])}",
            first_name: user.first_name,
            last_name: user.last_name,
            status: "active",
            inserted_at: now,
            updated_at: now
          }
        ],
        returning: [:id]
      )

    {user, student_id}
  end

  defp user_with_role_fixture(institution_id, slug) do
    {:ok, user} =
      Accounts.register_user(%{
        email: unique_user_email(),
        password: @fixture_password,
        password_confirmation: @fixture_password
      })

    user =
      user
      |> Ecto.Changeset.change(
        institution_id: institution_id,
        first_name: "Test",
        last_name: String.capitalize(slug)
      )
      |> Repo.update!()

    now = DateTime.utc_now(:second)

    {1, [%{id: role_id}]} =
      Repo.insert_all(
        "roles",
        [
          %{
            institution_id: institution_id,
            name: String.capitalize(slug),
            slug: slug,
            permissions: [],
            inserted_at: now,
            updated_at: now
          }
        ],
        returning: [:id]
      )

    Repo.insert_all("user_roles", [
      %{user_id: user.id, role_id: role_id, inserted_at: now}
    ])

    user
  end

  defp submission_fixture(scope, institution_id, year_id, student_id) do
    path = Path.join(System.tmp_dir!(), "fee-proof-#{System.unique_integer([:positive])}.pdf")
    File.write!(path, "%PDF-1.4 test proof")
    on_exit(fn -> File.rm(path) end)

    assert Repo.one!(
             from student in "students", where: student.id == ^student_id, select: student.user_id
           ) ==
             scope.user.id

    {:ok, submission} =
      Finance.create_submission(
        scope,
        %{
          "academic_year_id" => to_string(year_id),
          "period_type" => "semester",
          "period_label" => "Semester 1"
        },
        path,
        %{client_name: "proof.pdf", client_type: "application/pdf"}
      )

    assert submission.institution_id == institution_id
    submission
  end
end

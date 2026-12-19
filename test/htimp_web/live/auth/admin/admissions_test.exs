defmodule HtimpWeb.Admin.AdmissionsTest do
  use HtimpWeb.ConnCase, async: false

  import Phoenix.LiveViewTest
  import Htimp.AccountsFixtures

  alias Htimp.Accounts
  alias Htimp.Admissions.Applicant
  alias Htimp.Context.Admissions
  alias Htimp.Repo
  alias Htimp.Schema.Programme

  setup do
    staff_email = "admissions-staff-#{System.unique_integer([:positive])}@example.test"
    previous_emails = Application.get_env(:htimp, :admissions_staff_emails)
    Application.put_env(:htimp, :admissions_staff_emails, [staff_email])

    on_exit(fn ->
      if previous_emails do
        Application.put_env(:htimp, :admissions_staff_emails, previous_emails)
      else
        Application.delete_env(:htimp, :admissions_staff_emails)
      end
    end)

    %{staff_email: staff_email}
  end

  test "authorized staff can review and save an application", %{
    conn: conn,
    staff_email: staff_email
  } do
    {programme, academic_year_id} = programme_fixture()
    reference = "HTIMP-#{System.unique_integer([:positive])}"

    {:ok, applicant} =
      Admissions.create_applicant(
        reference,
        %{
          "programme" => programme.code,
          "first_name" => "Demo",
          "last_name" => "Applicant",
          "email" => "applicant@example.test"
        },
        %{}
      )

    {:ok, user} =
      Accounts.register_user(
        valid_user_attributes(
          email: staff_email,
          password: valid_user_password()
        )
      )

    conn = log_in_user(conn, user)
    {:ok, view, _html} = live(conn, ~p"/admin/admissions")

    assert has_element?(view, "#admissions-page")
    assert has_element?(view, "#select-application-#{applicant.id}")

    view
    |> element("#select-application-#{applicant.id}")
    |> render_click()

    assert has_element?(view, "#application-review-form")

    view
    |> form("#application-review-form",
      review: %{
        "status" => "offered",
        "academic_year_id" => to_string(academic_year_id),
        "decision_notes" => "Offer approved"
      }
    )
    |> render_submit()

    reviewed_applicant = Repo.get!(Applicant, applicant.id)
    assert reviewed_applicant.status == "offered"
    assert reviewed_applicant.decision_notes == "Offer approved"
    assert reviewed_applicant.reviewed_by_id == user.id
    assert reviewed_applicant.reviewed_at
  end

  defp programme_fixture do
    now = DateTime.utc_now() |> DateTime.truncate(:second)
    institution_name = "Admin admissions test #{System.unique_integer([:positive])}"

    {1, [%{id: institution_id}]} =
      Repo.insert_all(
        "institutions",
        [%{name: institution_name, inserted_at: now, updated_at: now}],
        returning: [:id]
      )

    programme =
      %Programme{}
      |> Programme.changeset(%{
        institution_id: institution_id,
        name: "Diploma Programme",
        code: "diploma-#{System.unique_integer([:positive])}",
        duration_months: 36,
        is_published: true
      })
      |> Repo.insert!()

    {1, [%{id: academic_year_id}]} =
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

    {programme, academic_year_id}
  end
end

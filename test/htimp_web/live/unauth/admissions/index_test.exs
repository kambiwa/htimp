defmodule HtimpWeb.Unauth.Admissions.IndexTest do
  use HtimpWeb.ConnCase, async: true

  import Phoenix.LiveViewTest

  alias Htimp.Admissions.Applicant
  alias Htimp.Context.Admissions
  alias Htimp.Repo
  alias Htimp.Schema.Programme

  test "continues after selecting a programme", %{conn: conn} do
    programme = programme_fixture()
    {:ok, view, _html} = live(conn, ~p"/admissions")

    view
    |> form("#application-form", applicant: %{"programme" => programme.code})
    |> render_submit()

    assert has_element?(view, "#application-form button[phx-click='back']")
  end

  test "stores submissions in the applications table" do
    programme = programme_fixture()
    reference = "HTIMP-#{System.unique_integer([:positive])}"

    attrs = %{
      "programme" => programme.code,
      "first_name" => "Mweembo",
      "last_name" => "Kambiwa",
      "email" => "mwembo@example.com",
      "phone" => "+260975087403",
      "nrc_number" => "123456788456",
      "address" => "Pendela Road",
      "school_name" => "Test School",
      "exam_year" => "2016",
      "declaration" => "true"
    }

    assert {:ok, application} =
             Admissions.create_applicant(reference, attrs, %{"results" => "results.pdf"})

    assert application.reference_no == reference
    assert application.reference == reference
    assert application.programme_id == programme.id
    assert application.phone_no == "+260975087403"
    assert application.nrc_no == "123456788456"
    assert application.qualifications["school_name"] == "Test School"
    assert application.qualifications["declaration"]
    assert application.qualifications["documents"] == %{"results" => "results.pdf"}

    stored_application = Repo.get!(Applicant, application.id)
    assert stored_application.reference_no == reference
    assert stored_application.qualifications["documents"] == %{"results" => "results.pdf"}
  end

  defp programme_fixture do
    now = DateTime.utc_now() |> DateTime.truncate(:second)
    institution_name = "Admissions test #{System.unique_integer([:positive])}"

    {1, [%{id: institution_id}]} =
      Repo.insert_all(
        "institutions",
        [%{name: institution_name, inserted_at: now, updated_at: now}],
        returning: [:id]
      )

    %Programme{}
    |> Programme.changeset(%{
      institution_id: institution_id,
      name: "Diploma Programme",
      code: "diploma",
      duration_months: 36,
      is_published: true
    })
    |> Repo.insert!()
  end
end

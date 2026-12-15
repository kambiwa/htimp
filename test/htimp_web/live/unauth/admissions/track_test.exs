defmodule HtimpWeb.Unauth.Admissions.TrackTest do
  use HtimpWeb.ConnCase, async: true

  import Phoenix.LiveViewTest

  alias Htimp.Context.Admissions
  alias Htimp.Repo
  alias Htimp.Schema.Programme

  test "finds an application only when the reference and email match", %{conn: conn} do
    programme = programme_fixture()

    assert {:ok, application} =
             Admissions.create_applicant(
               Admissions.new_reference(),
               %{
                 "programme" => programme.code,
                 "first_name" => "Mweembo",
                 "last_name" => "Kambiwa",
                 "email" => "mwembo@example.com"
               },
               %{}
             )

    {:ok, view, _html} = live(conn, ~p"/admissions/track")

    view
    |> form("#track-form",
      lookup: %{"reference" => application.reference_no, "email" => "wrong@example.com"}
    )
    |> render_submit()

    assert has_element?(view, "#track-not-found")

    view
    |> form("#track-form",
      lookup: %{
        "reference" => String.downcase(application.reference_no),
        "email" => "mwembo@example.com"
      }
    )
    |> render_submit()

    assert has_element?(view, "#track-result")
    refute has_element?(view, "#track-not-found")
  end

  defp programme_fixture do
    now = DateTime.utc_now() |> DateTime.truncate(:second)
    institution_name = "Tracking test #{System.unique_integer([:positive])}"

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

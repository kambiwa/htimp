defmodule Htimp.AdmissionsLifecycleTest do
  use Htimp.DataCase, async: false

  import Ecto.Query
  import Swoosh.TestAssertions

  alias Htimp.Accounts
  alias Htimp.Accounts.User
  alias Htimp.Admissions.Applicant
  alias Htimp.Context.Admissions
  alias Htimp.Repo
  alias Htimp.Schema.Programme

  test "an accepted offer creates a confirmed account, student, role, and intake enrolment" do
    {programme, institution_id, academic_year_id} = lifecycle_fixture()

    {:ok, applicant} =
      Admissions.create_applicant(
        "HTIMP-LIFECYCLE-#{System.unique_integer([:positive])}",
        %{
          "programme" => programme.code,
          "first_name" => "Ada",
          "last_name" => "Student",
          "email" => "ada.lifecycle@example.test",
          "phone" => "0977000000"
        },
        %{}
      )

    assert {:ok, %{status: "offered"} = offered} =
             Admissions.update_review(
               applicant,
               %{
                 "status" => "offered",
                 "academic_year_id" => to_string(academic_year_id)
               },
               nil
             )

    assert offered.academic_year_id == academic_year_id

    assert_email_sent(fn email ->
      assert email.subject == "HTIMP admission offer"
      send(self(), {:offer_token, url_token(email.text_body, "/admissions/respond?")})
    end)

    assert_received {:offer_token, offer_token}
    assert Admissions.get_offer_by_token(offer_token)

    assert {:ok, %{decision: :accepted, registration_token: registration_token}} =
             Admissions.respond_to_offer(offer_token, "accept")

    assert {:error, :invalid_or_expired_offer} =
             Admissions.respond_to_offer(offer_token, "accept")

    assert %{account_exists?: false} = Admissions.registration_application(registration_token)

    assert {:ok, %{student_no: student_no, id: student_id}} =
             Admissions.complete_student_registration(nil, registration_token, %{
               "password" => "a sufficiently long password",
               "password_confirmation" => "a sufficiently long password"
             })

    assert student_no =~ ~r/^HTIMP-\d{4}-\d{6}$/

    assert %User{confirmed_at: %DateTime{}, institution_id: ^institution_id} =
             Repo.get_by(User, email: "ada.lifecycle@example.test")

    assert %{id: ^student_id, user_id: user_id, student_no: ^student_no} =
             Repo.one(
               from student in "students",
                 where: student.application_id == ^applicant.id,
                 select: %{
                   id: student.id,
                   user_id: student.user_id,
                   student_no: student.student_no
                 }
             )

    assert Repo.exists?(
             from enrolment in "enrolments",
               where:
                 enrolment.student_id == ^student_id and
                   enrolment.programme_id == ^programme.id and
                   enrolment.academic_year_id == ^academic_year_id and
                   enrolment.status == "enrolled"
           )

    assert Repo.exists?(
             from user_role in "user_roles",
               join: role in "roles",
               on: role.id == user_role.role_id,
               where: user_role.user_id == ^user_id and role.slug == "student"
           )

    assert %Applicant{status: "registered", user_id: ^user_id} =
             Repo.get!(Applicant, applicant.id)

    assert is_nil(Admissions.registration_application(registration_token))
  end

  test "an offer cannot be accepted after it has been declined" do
    {programme, _institution_id, academic_year_id} = lifecycle_fixture()

    {:ok, applicant} =
      Admissions.create_applicant(
        "HTIMP-DECLINE-#{System.unique_integer([:positive])}",
        %{
          "programme" => programme.code,
          "first_name" => "Grace",
          "last_name" => "Applicant",
          "email" => "grace.lifecycle@example.test"
        },
        %{}
      )

    assert {:ok, _} =
             Admissions.update_review(
               applicant,
               %{
                 "status" => "offered",
                 "academic_year_id" => to_string(academic_year_id)
               },
               nil
             )

    assert_email_sent(fn email ->
      send(self(), {:offer_token, url_token(email.text_body, "/admissions/respond?")})
    end)

    assert_received {:offer_token, offer_token}
    assert {:ok, %{decision: :declined}} = Admissions.respond_to_offer(offer_token, "decline")

    assert {:error, :invalid_or_expired_offer} =
             Admissions.respond_to_offer(offer_token, "accept")
  end

  test "an existing applicant account is linked when completing registration" do
    {programme, institution_id, academic_year_id} = lifecycle_fixture()
    email = "existing.lifecycle@example.test"

    {:ok, user} =
      Accounts.register_user(%{
        email: email,
        password: "a sufficiently long password"
      })

    {:ok, applicant} =
      Admissions.create_applicant(
        "HTIMP-EXISTING-#{System.unique_integer([:positive])}",
        %{
          "programme" => programme.code,
          "first_name" => "Existing",
          "last_name" => "Applicant",
          "email" => email
        },
        %{}
      )

    assert {:ok, _} =
             Admissions.update_review(
               applicant,
               %{
                 "status" => "offered",
                 "academic_year_id" => to_string(academic_year_id)
               },
               nil
             )

    assert_email_sent(fn email ->
      send(self(), {:offer_token, url_token(email.text_body, "/admissions/respond?")})
    end)

    assert_received {:offer_token, offer_token}

    assert {:ok, %{registration_token: registration_token}} =
             Admissions.respond_to_offer(offer_token, "accept")

    assert %{account_exists?: true} = Admissions.registration_application(registration_token)

    assert {:ok, student} =
             Admissions.complete_student_registration(%{user: user}, registration_token)

    assert Repo.get_by!(User, id: user.id).confirmed_at
    assert Repo.get_by!(User, id: user.id).institution_id == institution_id
    assert Repo.get_by!(User, email: email).id == user.id
    assert student.id
  end

  defp lifecycle_fixture do
    now = DateTime.utc_now(:second)
    suffix = System.unique_integer([:positive])

    {1, [%{id: institution_id}]} =
      Repo.insert_all(
        "institutions",
        [%{name: "Lifecycle #{suffix}", inserted_at: now, updated_at: now}],
        returning: [:id]
      )

    programme =
      %Programme{}
      |> Programme.changeset(%{
        institution_id: institution_id,
        name: "Lifecycle Programme",
        code: "LIFE-#{suffix}",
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

    {1, _} =
      Repo.insert_all("roles", [
        %{
          institution_id: institution_id,
          name: "Student",
          slug: "student",
          permissions: ["profile:read"],
          inserted_at: now,
          updated_at: now
        }
      ])

    {programme, institution_id, academic_year_id}
  end

  defp url_token(body, path) do
    url =
      body
      |> String.split()
      |> Enum.find(&String.contains?(&1, path))

    url
    |> URI.parse()
    |> Map.fetch!(:query)
    |> URI.decode_query()
    |> Map.fetch!("token")
  end
end

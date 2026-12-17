defmodule HtimpWeb.Admin.UsersTest do
  use HtimpWeb.ConnCase, async: false

  import Phoenix.LiveViewTest
  import Htimp.AccountsFixtures
  import Ecto.Query

  alias Htimp.Accounts
  alias Htimp.Accounts.User
  alias Htimp.Accounts.UserManagement
  alias Htimp.Repo

  setup %{conn: conn} do
    institution_id = institution_fixture()
    admin_role_id = role_fixture(institution_id, "admin", "Institution administrator")
    staff_role_id = role_fixture(institution_id, "lecturer", "Lecturer")

    {:ok, manager} =
      Accounts.register_user(
        valid_user_attributes(
          email: "manager-#{System.unique_integer([:positive])}@example.test",
          password: valid_user_password()
        )
      )

    Repo.update_all(
      from(user in User, where: user.id == ^manager.id),
      set: [institution_id: institution_id]
    )

    manager = Accounts.get_user!(manager.id)
    assign_role(manager.id, admin_role_id)
    scope = Accounts.Scope.for_user(manager)
    conn = log_in_user(conn, manager)

    %{
      conn: conn,
      manager: manager,
      scope: scope,
      institution_id: institution_id,
      staff_role_id: staff_role_id
    }
  end

  test "institution admins create, edit, deactivate, and delete scoped users", %{
    conn: conn,
    institution_id: institution_id,
    staff_role_id: staff_role_id
  } do
    {:ok, view, _html} = live(conn, ~p"/admin/users")

    assert has_element?(view, "#user-management")
    assert has_element?(view, "#users-list")

    view
    |> element("#new-user-button")
    |> render_click()

    assert has_element?(view, "#user-management-form")

    attrs = %{
      "first_name" => "New",
      "last_name" => "Staff",
      "email" => "new-staff-#{System.unique_integer([:positive])}@example.test",
      "phone_no" => "+260975000001",
      "role_ids" => [to_string(staff_role_id)],
      "password" => "Temporary password 123!",
      "password_confirmation" => "Temporary password 123!"
    }

    view
    |> form("#user-management-form", user: attrs)
    |> render_submit()

    user = Repo.get_by!(User, email: attrs["email"])
    assert user.institution_id == institution_id
    assert user.status == "active"

    assert [^staff_role_id] =
             Repo.all(
               from user_role in "user_roles",
                 where: user_role.user_id == ^user.id,
                 select: user_role.role_id
             )

    view
    |> element("#edit-user-#{user.id}")
    |> render_click()

    edit_attrs =
      attrs
      |> Map.drop(["password", "password_confirmation"])
      |> Map.merge(%{"first_name" => "Updated", "email" => user.email})

    view
    |> form("#user-management-form", user: edit_attrs)
    |> render_submit()

    assert Repo.get!(User, user.id).first_name == "Updated"

    session_token = Accounts.generate_user_session_token(user)

    view
    |> element("#toggle-user-#{user.id}")
    |> render_click()

    assert Repo.get!(User, user.id).status == "inactive"
    assert Accounts.get_user_by_session_token(session_token) == nil
    assert Accounts.get_user_by_email_and_password(user.email, attrs["password"]) == nil

    view
    |> element("#delete-user-#{user.id}")
    |> render_click()

    assert has_element?(view, "#delete-user-dialog")

    view
    |> element("#confirm-delete-user")
    |> render_click()

    assert Repo.get(User, user.id) == nil
  end

  test "institution admins cannot manage other institutions or their own access", %{
    scope: scope,
    manager: manager
  } do
    foreign_institution_id = institution_fixture()

    {:ok, foreign_user} =
      Accounts.register_user(
        valid_user_attributes(
          email: "foreign-#{System.unique_integer([:positive])}@example.test",
          password: valid_user_password()
        )
      )

    Repo.update_all(
      from(user in User, where: user.id == ^foreign_user.id),
      set: [institution_id: foreign_institution_id]
    )

    assert {:error, :not_found} = UserManagement.get_user(scope, foreign_user.id)
    assert {:error, :not_found} = UserManagement.delete_user(scope, foreign_user.id)
    assert {:error, :not_found} = UserManagement.get_user(scope, "not-an-id")
    assert {:error, :not_found} = UserManagement.delete_user(scope, "not-an-id")

    assert {:error, :cannot_manage_self} =
             UserManagement.set_user_status(scope, manager.id, "inactive")

    assert {:error, :cannot_manage_self} = UserManagement.delete_user(scope, manager.id)
  end

  test "platform superadmins can see institution users but cannot remove the last institution admin",
       %{
         manager: manager
       } do
    super_admin_role_id = role_fixture(nil, "super_admin", "Platform superadmin")

    {:ok, super_admin} =
      Accounts.register_user(
        valid_user_attributes(
          email: "super-admin-#{System.unique_integer([:positive])}@example.test",
          password: valid_user_password()
        )
      )

    assign_role(super_admin.id, super_admin_role_id)
    scope = Accounts.Scope.for_user(super_admin)

    assert {:ok, users} = UserManagement.list_users(scope)
    assert Enum.any?(users, &(&1.id == manager.id))

    assert {:error, :last_institution_admin} =
             UserManagement.set_user_status(scope, manager.id, "inactive")
  end

  test "ordinary users cannot open user management with a tenant-scoped superadmin role",
       %{conn: conn, institution_id: institution_id} do
    {:ok, user} =
      Accounts.register_user(
        valid_user_attributes(
          email: "regular-#{System.unique_integer([:positive])}@example.test",
          password: valid_user_password()
        )
      )

    Repo.update_all(
      from(record in User, where: record.id == ^user.id),
      set: [institution_id: institution_id]
    )

    tenant_super_admin_role_id =
      role_fixture(institution_id, "super_admin", "Tenant-scoped superadmin")

    assign_role(user.id, tenant_super_admin_role_id)

    user = Accounts.get_user!(user.id)
    assert {:error, :unauthorized} = UserManagement.access(Accounts.Scope.for_user(user))

    conn =
      conn
      |> log_in_user(user)
      |> get(~p"/admin/users")

    assert redirected_to(conn) == "/"
  end

  defp institution_fixture do
    now = DateTime.utc_now(:second)

    {1, [%{id: id}]} =
      Repo.insert_all(
        "institutions",
        [
          %{
            name: "User management #{System.unique_integer([:positive])}",
            inserted_at: now,
            updated_at: now
          }
        ],
        returning: [:id]
      )

    id
  end

  defp role_fixture(institution_id, slug, name) do
    query = from role in "roles", where: role.slug == ^slug

    query =
      if is_nil(institution_id),
        do: where(query, [role], is_nil(role.institution_id)),
        else: where(query, [role], role.institution_id == ^institution_id)

    case Repo.one(from role in query, select: role.id, limit: 1) do
      nil ->
        now = DateTime.utc_now(:second)

        {1, [%{id: id}]} =
          Repo.insert_all(
            "roles",
            [
              %{
                institution_id: institution_id,
                slug: slug,
                name: name,
                description: name,
                permissions: ["users:manage"],
                inserted_at: now,
                updated_at: now
              }
            ],
            returning: [:id]
          )

        id

      id ->
        id
    end
  end

  defp assign_role(user_id, role_id) do
    now = DateTime.utc_now(:second)
    Repo.insert_all("user_roles", [%{user_id: user_id, role_id: role_id, inserted_at: now}])
  end
end

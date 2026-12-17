defmodule Htimp.Accounts.UserManagement do
  @moduledoc """
  Administrative user and role management.
  """

  import Ecto.Query, warn: false

  alias Ecto.Changeset
  alias Htimp.Accounts.{User, UserToken}
  alias Htimp.Repo

  def access(%{user: %User{id: id}}) when not is_nil(id) do
    case Repo.get(User, id) do
      %User{status: "active"} = user ->
        cond do
          has_role?(user.id, "super_admin", nil) ->
            {:ok, %{level: :platform, user: user}}

          user.institution_id && has_role?(user.id, "admin", user.institution_id) ->
            {:ok, %{level: :institution, user: user}}

          true ->
            {:error, :unauthorized}
        end

      _ ->
        {:error, :unauthorized}
    end
  end

  def access(_scope), do: {:error, :unauthorized}

  def list_users(scope, search \\ "")

  def list_users(scope, search) when is_binary(search) do
    with {:ok, access} <- access(scope) do
      query =
        from user in User,
          left_join: institution in "institutions",
          on: institution.id == user.institution_id,
          order_by: [asc: user.last_name, asc: user.first_name, asc: user.email],
          select: %{
            id: user.id,
            email: user.email,
            first_name: user.first_name,
            last_name: user.last_name,
            phone_no: user.phone_no,
            status: user.status,
            confirmed_at: user.confirmed_at,
            institution_id: user.institution_id,
            institution_name: institution.name
          }

      query =
        case access.level do
          :platform ->
            query

          :institution ->
            where(query, [user, _institution], user.institution_id == ^access.user.institution_id)
        end

      search = String.trim(search)

      query =
        if search == "" do
          query
        else
          pattern = "%#{search}%"

          where(
            query,
            [user, _institution],
            ilike(user.email, ^pattern) or
              ilike(fragment("COALESCE(?, '')", user.first_name), ^pattern) or
              ilike(fragment("COALESCE(?, '')", user.last_name), ^pattern) or
              ilike(fragment("COALESCE(?, '')", user.phone_no), ^pattern)
          )
        end

      users = Repo.all(query)
      roles_by_user = roles_by_user(Enum.map(users, & &1.id))

      {:ok, Enum.map(users, &Map.put(&1, :roles, Map.get(roles_by_user, &1.id, [])))}
    end
  end

  def list_users(_scope, _search), do: {:error, :invalid_search}

  def list_institutions(scope) do
    with {:ok, access} <- access(scope) do
      query =
        from institution in "institutions",
          order_by: institution.name,
          select: %{id: institution.id, name: institution.name}

      query =
        case access.level do
          :platform ->
            query

          :institution ->
            where(query, [institution], institution.id == ^access.user.institution_id)
        end

      {:ok, Repo.all(query)}
    end
  end

  def list_roles(scope, institution_id) do
    with {:ok, access} <- access(scope),
         {:ok, institution_id} <- resolve_institution(access, institution_id) do
      query =
        from role in "roles",
          order_by: [asc: role.name],
          select: %{
            id: role.id,
            slug: role.slug,
            name: role.name,
            description: role.description,
            permissions: role.permissions
          }

      query =
        if is_nil(institution_id) do
          where(query, [role], is_nil(role.institution_id))
        else
          where(query, [role], role.institution_id == ^institution_id)
        end

      {:ok, Repo.all(query)}
    end
  end

  def get_user(scope, id) do
    with {:ok, access} <- access(scope),
         %User{} = user <- manageable_user(access, id) do
      {:ok, user, user_role_ids(user.id)}
    else
      {:error, _reason} = error -> error
      nil -> {:error, :not_found}
    end
  end

  def create_user(scope, attrs) when is_map(attrs) do
    with {:ok, access} <- access(scope),
         {:ok, institution_id} <- create_institution_id(access, attrs["institution_id"]),
         {:ok, role_ids} <- parse_role_ids(attrs["role_ids"]),
         :ok <- validate_role_ids(access, institution_id, role_ids) do
      changeset =
        %User{}
        |> User.management_changeset(attrs)
        |> User.password_changeset(attrs)
        |> Changeset.put_change(:institution_id, institution_id)
        |> Changeset.put_change(:status, "active")
        |> Changeset.put_change(:confirmed_at, DateTime.utc_now(:second))

      Repo.transact(fn ->
        with {:ok, user} <- Repo.insert(changeset),
             :ok <- replace_user_roles(user.id, role_ids) do
          {:ok, user}
        end
      end)
    end
  end

  def update_user(scope, id, attrs) when is_map(attrs) do
    with {:ok, access} <- access(scope),
         %User{} = user <- manageable_user(access, id),
         false <- user.id == access.user.id,
         {:ok, role_ids} <- parse_role_ids(attrs["role_ids"]),
         :ok <- validate_role_ids(access, user.institution_id, role_ids),
         :ok <- ensure_admins_remain(user, role_ids, user.status) do
      changeset = User.management_changeset(user, attrs)
      email_changed? = Changeset.get_change(changeset, :email) != nil
      roles_changed? = Enum.sort(user_role_ids(user.id)) != Enum.sort(role_ids)

      case Repo.transact(fn ->
             with {:ok, updated_user} <- Repo.update(changeset),
                  :ok <- replace_user_roles(updated_user.id, role_ids) do
               expired_sessions =
                 if email_changed? or roles_changed?,
                   do: expire_sessions(updated_user.id),
                   else: []

               {:ok, {updated_user, expired_sessions}}
             end
           end) do
        {:ok, {updated_user, expired_sessions}} -> {:ok, updated_user, expired_sessions}
        {:error, reason} -> {:error, reason}
      end
    else
      {:error, _reason} = error -> error
      true -> {:error, :cannot_manage_self}
      nil -> {:error, :not_found}
    end
  end

  def set_user_status(scope, id, status) when status in ["active", "inactive"] do
    with {:ok, access} <- access(scope),
         %User{} = user <- manageable_user(access, id),
         :ok <- prevent_self_deactivation(access, user, status),
         :ok <- ensure_admins_remain(user, user_role_ids(user.id), status) do
      changeset = User.status_changeset(user, status)

      case Repo.transact(fn ->
             with {:ok, updated_user} <- Repo.update(changeset) do
               expired_sessions =
                 if status == "inactive" and user.status != "inactive",
                   do: expire_sessions(updated_user.id),
                   else: []

               {:ok, {updated_user, expired_sessions}}
             end
           end) do
        {:ok, {updated_user, expired_sessions}} -> {:ok, updated_user, expired_sessions}
        {:error, reason} -> {:error, reason}
      end
    else
      {:error, _reason} = error -> error
      nil -> {:error, :not_found}
    end
  end

  def set_user_status(_scope, _id, _status), do: {:error, :invalid_status}

  def delete_user(scope, id) do
    with {:ok, access} <- access(scope),
         %User{} = user <- manageable_user(access, id),
         false <- user.id == access.user.id,
         :ok <- ensure_admins_remain(user, [], "inactive") do
      case Repo.transact(fn ->
             expired_sessions = session_tokens(user.id)

             with {:ok, deleted_user} <- Repo.delete(user) do
               {:ok, {deleted_user, expired_sessions}}
             end
           end) do
        {:ok, {deleted_user, expired_sessions}} -> {:ok, deleted_user, expired_sessions}
        {:error, reason} -> {:error, reason}
      end
    else
      {:error, _reason} = error -> error
      true -> {:error, :cannot_manage_self}
      nil -> {:error, :not_found}
    end
  end

  defp resolve_institution(%{level: :institution, user: user}, _institution_id),
    do: {:ok, user.institution_id}

  defp resolve_institution(%{level: :platform}, institution_id) do
    with {:ok, institution_id} <- parse_optional_id(institution_id),
         true <- is_nil(institution_id) or institution_exists?(institution_id) do
      {:ok, institution_id}
    else
      false -> {:error, :invalid_institution}
      {:error, _reason} = error -> error
    end
  end

  defp create_institution_id(%{level: :institution, user: user}, _institution_id),
    do: {:ok, user.institution_id}

  defp create_institution_id(%{level: :platform} = access, institution_id),
    do: resolve_institution(access, institution_id)

  defp validate_role_ids(_access, _institution_id, []), do: {:error, :role_required}

  defp validate_role_ids(access, institution_id, role_ids) do
    roles =
      Repo.all(
        from role in "roles",
          where: role.id in ^role_ids,
          select: %{id: role.id, slug: role.slug, institution_id: role.institution_id}
      )

    cond do
      length(roles) != length(role_ids) ->
        {:error, :invalid_role}

      access.level == :institution and
          Enum.any?(roles, &(&1.institution_id != access.user.institution_id)) ->
        {:error, :invalid_role}

      is_nil(institution_id) and
          (Enum.any?(roles, &(not is_nil(&1.institution_id))) or
             not Enum.any?(roles, &(&1.slug == "super_admin"))) ->
        {:error, :invalid_role}

      not is_nil(institution_id) and
          Enum.any?(roles, &(&1.institution_id != institution_id or &1.slug == "super_admin")) ->
        {:error, :invalid_role}

      true ->
        :ok
    end
  end

  defp parse_role_ids(nil), do: {:ok, []}
  defp parse_role_ids(value) when is_binary(value), do: parse_role_ids([value])

  defp parse_role_ids(values) when is_list(values) do
    Enum.reduce_while(values, {:ok, []}, fn value, {:ok, ids} ->
      case value do
        id when is_integer(id) and id > 0 ->
          {:cont, {:ok, [id | ids]}}

        value when is_binary(value) ->
          case Integer.parse(value) do
            {id, ""} when id > 0 -> {:cont, {:ok, [id | ids]}}
            _ -> {:halt, {:error, :invalid_role}}
          end

        _ ->
          {:halt, {:error, :invalid_role}}
      end
    end)
    |> case do
      {:ok, ids} -> {:ok, Enum.uniq(ids)}
      error -> error
    end
  end

  defp parse_role_ids(_values), do: {:error, :invalid_role}

  defp parse_optional_id(nil), do: {:ok, nil}
  defp parse_optional_id(""), do: {:ok, nil}

  defp parse_optional_id(value) when is_binary(value) do
    case Integer.parse(value) do
      {id, ""} when id > 0 -> {:ok, id}
      _ -> {:error, :invalid_institution}
    end
  end

  defp parse_optional_id(value) when is_integer(value) and value > 0, do: {:ok, value}
  defp parse_optional_id(_value), do: {:error, :invalid_institution}

  defp institution_exists?(id) do
    Repo.one(
      from institution in "institutions", where: institution.id == ^id, select: institution.id
    ) !=
      nil
  end

  defp manageable_user(access, id) do
    case parse_user_id(id) do
      {:ok, id} ->
        find_manageable_user(access, id)

      {:error, :invalid_id} ->
        nil
    end
  end

  defp find_manageable_user(%{level: :platform}, id), do: Repo.get(User, id)

  defp find_manageable_user(%{level: :institution, user: actor}, id) do
    Repo.one(
      from user in User,
        where: user.id == ^id and user.institution_id == ^actor.institution_id
    )
  end

  defp parse_user_id(id) when is_integer(id) and id > 0, do: {:ok, id}

  defp parse_user_id(id) when is_binary(id) do
    case Integer.parse(id) do
      {id, ""} when id > 0 -> {:ok, id}
      _ -> {:error, :invalid_id}
    end
  end

  defp parse_user_id(_id), do: {:error, :invalid_id}

  defp has_role?(user_id, slug, institution_id) do
    query =
      from user_role in "user_roles",
        join: role in "roles",
        on: role.id == user_role.role_id,
        where: user_role.user_id == ^user_id and role.slug == ^slug,
        select: role.id,
        limit: 1

    query =
      if is_nil(institution_id) do
        where(query, [_user_role, role], is_nil(role.institution_id))
      else
        where(query, [_user_role, role], role.institution_id == ^institution_id)
      end

    Repo.one(query) != nil
  end

  defp user_role_ids(user_id) do
    Repo.all(
      from user_role in "user_roles",
        where: user_role.user_id == ^user_id,
        select: user_role.role_id
    )
  end

  defp roles_by_user([]), do: %{}

  defp roles_by_user(user_ids) do
    from(user_role in "user_roles",
      join: role in "roles",
      on: role.id == user_role.role_id,
      where: user_role.user_id in ^user_ids,
      select: %{
        user_id: user_role.user_id,
        id: role.id,
        slug: role.slug,
        name: role.name,
        permissions: role.permissions
      }
    )
    |> Repo.all()
    |> Enum.group_by(& &1.user_id, &Map.drop(&1, [:user_id]))
  end

  defp replace_user_roles(user_id, role_ids) do
    Repo.delete_all(from user_role in "user_roles", where: user_role.user_id == ^user_id)
    now = DateTime.utc_now(:second)

    Repo.insert_all(
      "user_roles",
      Enum.map(role_ids, &%{user_id: user_id, role_id: &1, inserted_at: now})
    )

    :ok
  end

  defp ensure_admins_remain(user, role_ids, status) do
    next_role_slugs =
      if role_ids == [] do
        []
      else
        Repo.all(from role in "roles", where: role.id in ^role_ids, select: role.slug)
      end

    cond do
      user.status == "active" and has_role?(user.id, "super_admin", nil) and
        (status != "active" or "super_admin" not in next_role_slugs) and
          not another_active_admin?(user, "super_admin") ->
        {:error, :last_super_admin}

      user.status == "active" and has_role?(user.id, "admin", user.institution_id) and
        (status != "active" or "admin" not in next_role_slugs) and
          not another_active_admin?(user, "admin") ->
        {:error, :last_institution_admin}

      true ->
        :ok
    end
  end

  defp another_active_admin?(user, slug) do
    query =
      from other_user in User,
        join: user_role in "user_roles",
        on: user_role.user_id == other_user.id,
        join: role in "roles",
        on: role.id == user_role.role_id,
        where: other_user.id != ^user.id and other_user.status == "active" and role.slug == ^slug,
        select: other_user.id,
        limit: 1

    query =
      if slug == "admin" do
        where(query, [other_user, _user_role, role], role.institution_id == ^user.institution_id)
      else
        where(query, [_other_user, _user_role, role], is_nil(role.institution_id))
      end

    Repo.one(query) != nil
  end

  defp prevent_self_deactivation(access, user, "inactive") do
    if user.id == access.user.id, do: {:error, :cannot_manage_self}, else: :ok
  end

  defp prevent_self_deactivation(_access, _user, _status), do: :ok

  defp expire_sessions(user_id) do
    tokens = session_tokens(user_id)

    Repo.delete_all(
      from token in UserToken, where: token.user_id == ^user_id and token.context == "session"
    )

    tokens
  end

  defp session_tokens(user_id) do
    Repo.all(
      from token in UserToken,
        where: token.user_id == ^user_id and token.context == "session",
        select: %{token: token.token}
    )
  end
end

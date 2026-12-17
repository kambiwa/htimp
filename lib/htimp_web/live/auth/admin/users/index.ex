defmodule HtimpWeb.Admin.Users.Index do
  use HtimpWeb, :live_view

  alias Htimp.Accounts.User
  alias Htimp.Accounts.UserManagement
  alias HtimpWeb.UserAuth

  @impl true
  def mount(_params, _session, socket) do
    scope = socket.assigns.current_scope

    with {:ok, access} <- UserManagement.access(scope),
         {:ok, institutions} <- UserManagement.list_institutions(scope),
         institution_id = default_institution_id(access, institutions),
         {:ok, roles} <- UserManagement.list_roles(scope, institution_id),
         {:ok, users} <- UserManagement.list_users(scope) do
      {:ok,
       socket
       |> assign(
         page_title: "User Management",
         user_name: scope.user.email,
         user_role:
           if(access.level == :platform,
             do: "Platform administrator",
             else: "Institution administrator"
           ),
         access_level: access.level,
         institutions: institutions,
         selected_institution_id: institution_id,
         role_options: roles,
         search: "",
         search_form: to_form(%{"query" => ""}, as: :search),
         user_count: length(users),
         pending_delete: nil,
         form_mode: nil,
         user_form: nil,
         editing_user_id: nil
       )
       |> stream(:users, users)}
    else
      {:error, :unauthorized} ->
        {:ok,
         socket
         |> put_flash(:error, "You do not have permission to manage users.")
         |> redirect(to: ~p"/")}

      {:error, reason} ->
        raise "Unable to load user management: #{inspect(reason)}"
    end
  end

  @impl true
  def handle_event("search", %{"search" => %{"query" => query}}, socket) do
    case UserManagement.list_users(socket.assigns.current_scope, query) do
      {:ok, users} ->
        {:noreply,
         socket
         |> assign(
           search: query,
           search_form: to_form(%{"query" => query}, as: :search),
           user_count: length(users)
         )
         |> stream(:users, users, reset: true)}

      {:error, :unauthorized} ->
        {:noreply, redirect(socket, to: ~p"/")}

      {:error, reason} ->
        {:noreply, show_error(socket, reason)}
    end
  end

  def handle_event("search", _params, socket) do
    {:noreply, put_flash(socket, :error, "Enter a valid search value.")}
  end

  def handle_event("new", _params, socket) do
    {:noreply,
     assign(socket,
       form_mode: :new,
       editing_user_id: nil,
       user_form: to_form(new_user_params(socket.assigns.selected_institution_id), as: :user)
     )}
  end

  def handle_event("edit", %{"id" => id}, socket) do
    scope = socket.assigns.current_scope

    with {:ok, %User{} = user, role_ids} <- UserManagement.get_user(scope, id),
         {:ok, roles} <- UserManagement.list_roles(scope, user.institution_id) do
      {:noreply,
       socket
       |> assign(
         form_mode: :edit,
         editing_user_id: user.id,
         selected_institution_id: institution_id_value(user.institution_id),
         role_options: roles,
         user_form: to_form(user_form_params(user, role_ids), as: :user)
       )}
    else
      {:error, reason} -> {:noreply, show_error(socket, reason)}
    end
  end

  def handle_event("institution_changed", %{"user" => params}, socket) do
    institution_id = params["institution_id"] || socket.assigns.selected_institution_id

    case UserManagement.list_roles(socket.assigns.current_scope, institution_id) do
      {:ok, roles} ->
        {:noreply,
         assign(socket,
           selected_institution_id: institution_id,
           role_options: roles,
           user_form: to_form(params, as: :user)
         )}

      {:error, reason} ->
        {:noreply, show_error(socket, reason)}
    end
  end

  def handle_event("save", %{"user" => params}, socket) do
    case socket.assigns.form_mode do
      :new ->
        case UserManagement.create_user(socket.assigns.current_scope, params) do
          {:ok, user} ->
            complete_save(socket, "Created account for #{user.email}.", [])

          {:error, %Ecto.Changeset{} = changeset} ->
            {:noreply, assign(socket, user_form: to_form(changeset, as: :user))}

          {:error, reason} ->
            {:noreply, show_error(socket, reason)}
        end

      :edit ->
        case UserManagement.update_user(
               socket.assigns.current_scope,
               socket.assigns.editing_user_id,
               params
             ) do
          {:ok, user, expired_sessions} ->
            complete_save(socket, "Updated account for #{user.email}.", expired_sessions)

          {:error, %Ecto.Changeset{} = changeset} ->
            {:noreply, assign(socket, user_form: to_form(changeset, as: :user))}

          {:error, reason} ->
            {:noreply, show_error(socket, reason)}
        end

      nil ->
        {:noreply, socket}
    end
  end

  def handle_event("set_status", %{"id" => id, "status" => status}, socket) do
    case UserManagement.set_user_status(socket.assigns.current_scope, id, status) do
      {:ok, user, expired_sessions} ->
        UserAuth.disconnect_sessions(expired_sessions)

        {:noreply,
         refresh_users(put_flash(socket, :info, "Updated #{user.email}'s account status."))}

      {:error, reason} ->
        {:noreply, show_error(socket, reason)}
    end
  end

  def handle_event("request_delete", %{"id" => id}, socket) do
    case UserManagement.get_user(socket.assigns.current_scope, id) do
      {:ok, user, _role_ids} ->
        {:noreply, assign(socket, pending_delete: %{id: user.id, email: user.email})}

      {:error, reason} ->
        {:noreply, show_error(socket, reason)}
    end
  end

  def handle_event("cancel_delete", _params, socket) do
    {:noreply, assign(socket, pending_delete: nil)}
  end

  def handle_event("delete", _params, %{assigns: %{pending_delete: %{id: id}}} = socket) do
    case UserManagement.delete_user(socket.assigns.current_scope, id) do
      {:ok, user, expired_sessions} ->
        UserAuth.disconnect_sessions(expired_sessions)

        {:noreply,
         socket
         |> assign(pending_delete: nil)
         |> put_flash(:info, "Deleted #{user.email}.")
         |> refresh_users()}

      {:error, reason} ->
        {:noreply, show_error(socket, reason)}
    end
  end

  def handle_event("delete", _params, socket), do: {:noreply, socket}

  def handle_event("close_form", _params, socket) do
    {:noreply, assign(socket, form_mode: nil, user_form: nil, editing_user_id: nil)}
  end

  defp complete_save(socket, message, expired_sessions) do
    UserAuth.disconnect_sessions(expired_sessions)

    socket =
      socket
      |> put_flash(:info, message)
      |> assign(form_mode: nil, user_form: nil, editing_user_id: nil)

    {:noreply, refresh_users(socket)}
  end

  defp refresh_users(socket) do
    case UserManagement.list_users(socket.assigns.current_scope, socket.assigns.search) do
      {:ok, users} ->
        socket
        |> assign(user_count: length(users))
        |> stream(:users, users, reset: true)

      {:error, :unauthorized} ->
        redirect(socket, to: ~p"/")
    end
  end

  defp default_institution_id(%{level: :institution, user: user}, _institutions),
    do: institution_id_value(user.institution_id)

  defp default_institution_id(%{level: :platform}, [institution | _institutions]),
    do: institution_id_value(institution.id)

  defp default_institution_id(%{level: :platform}, []), do: ""

  defp institution_id_value(nil), do: ""
  defp institution_id_value(id), do: to_string(id)

  defp new_user_params(institution_id) do
    %{
      "first_name" => "",
      "last_name" => "",
      "email" => "",
      "phone_no" => "",
      "password" => "",
      "password_confirmation" => "",
      "institution_id" => institution_id,
      "role_ids" => []
    }
  end

  defp user_form_params(user, role_ids) do
    %{
      "first_name" => user.first_name || "",
      "last_name" => user.last_name || "",
      "email" => user.email || "",
      "phone_no" => user.phone_no || "",
      "role_ids" => Enum.map(role_ids, &to_string/1)
    }
  end

  defp show_error(socket, :not_found),
    do: put_flash(socket, :error, "That user does not exist or is outside your institution.")

  defp show_error(socket, :cannot_manage_self),
    do:
      put_flash(
        socket,
        :error,
        "You cannot deactivate, edit roles for, or delete your own account."
      )

  defp show_error(socket, :last_super_admin),
    do: put_flash(socket, :error, "At least one active platform superadmin must remain.")

  defp show_error(socket, :last_institution_admin),
    do: put_flash(socket, :error, "At least one active institution administrator must remain.")

  defp show_error(socket, :role_required),
    do: put_flash(socket, :error, "Select at least one role.")

  defp show_error(socket, :invalid_role),
    do:
      put_flash(
        socket,
        :error,
        "One or more selected roles are not available for this institution."
      )

  defp show_error(socket, :invalid_institution),
    do: put_flash(socket, :error, "Select a valid institution.")

  defp show_error(socket, :unauthorized),
    do: put_flash(socket, :error, "You do not have permission to manage that user.")

  defp show_error(socket, :invalid_status),
    do: put_flash(socket, :error, "That account status is invalid.")

  defp show_error(socket, :invalid_search),
    do: put_flash(socket, :error, "Enter a valid search value.")

  defp show_error(socket, reason),
    do: put_flash(socket, :error, "Could not update the account: #{inspect(reason)}")

  def status_label("active"), do: "Active"
  def status_label("inactive"), do: "Inactive"
  def status_label(_status), do: "Unknown"
end

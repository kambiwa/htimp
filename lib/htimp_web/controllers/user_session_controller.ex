defmodule HtimpWeb.UserSessionController do
  use HtimpWeb, :controller

  alias Htimp.Accounts
  alias HtimpWeb.UserAuth

  def create(conn, params) do
    create(conn, params, "Welcome back!")
  end

  def reauthenticate(conn, _params) do
    conn
    |> put_session(:user_return_to, ~p"/users/settings")
    |> redirect(to: ~p"/users/log-in")
  end

  defp create(conn, %{"user" => %{"token" => token}} = params, _info) do
    result =
      if params["_action"] == "confirmed" do
        Accounts.confirm_user_by_magic_link(token)
      else
        Accounts.login_user_by_magic_link(token)
      end

    case result do
      {:ok, {user, expired_tokens}} ->
        UserAuth.disconnect_sessions(expired_tokens)

        message =
          if params["_action"] == "confirmed",
            do: "User confirmed successfully.",
            else: "Welcome back!"

        conn
        |> put_flash(:info, message)
        |> UserAuth.log_in_user(user)

      {:error, :not_found} ->
        conn
        |> put_flash(:error, "The link is invalid or it has expired.")
        |> redirect(to: ~p"/users/log-in")
    end
  end

  defp create(conn, %{"user" => user_params}, info) do
    %{"email" => email, "password" => password} = user_params

    if user = Accounts.get_user_by_email_and_password(email, password) do
      conn
      |> put_flash(:info, info)
      |> UserAuth.log_in_user(user, user_params)
    else
      # Don't reveal whether the email is registered
      conn
      |> put_flash(:error, "Invalid email or password")
      |> put_flash(:email, String.slice(email, 0, 160))
      |> redirect(to: ~p"/users/log-in")
    end
  end

  def update_password(conn, %{"user" => user_params} = params) do
    user = conn.assigns.current_scope.user
    true = Accounts.sudo_mode?(user)
    {:ok, {_user, expired_tokens}} = Accounts.update_user_password(user, user_params)

    # Disconnect all existing LiveViews for the old sessions
    UserAuth.disconnect_sessions(expired_tokens)

    conn
    |> put_session(:user_return_to, ~p"/users/settings")
    |> create(params, "Password updated successfully!")
  end

  def delete(conn, _params) do
    conn
    |> put_flash(:info, "Logged out successfully.")
    |> UserAuth.log_out_user()
  end
end

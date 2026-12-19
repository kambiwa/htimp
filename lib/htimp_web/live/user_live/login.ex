defmodule HtimpWeb.UserLive.Login do
  use HtimpWeb, :live_view

  alias Htimp.Accounts

  @impl true
  def render(assigns) do
    ~H"""
    <Layouts.app flash={@flash} current_scope={@current_scope}>
      <div class="mx-auto w-full max-w-md rounded-2xl border border-[#172D52]/10 bg-white p-6 shadow-sm dark:border-white/10 dark:bg-[#111E35] sm:p-8">
        <div class="mb-6 text-center">
          <p class="text-[0.65rem] font-bold uppercase tracking-[0.18em] text-[#8A6A00] dark:text-[#F2B900]">
            Institutional Portal
          </p>
          <h1 class="mt-1 text-2xl font-extrabold tracking-tight text-[#172D52] dark:text-slate-100">
            Log in
          </h1>
          <p class="mt-2 text-sm text-slate-500 dark:text-slate-400">
            <%= if @current_scope && @current_scope.user do %>
              You need to reauthenticate to perform sensitive actions on your account.
            <% else %>
              Don't have an account?
              <.link
                navigate={~p"/users/register"}
                class="font-semibold text-[#8A6A00] hover:underline dark:text-[#F2B900]"
              >
                Sign up
              </.link>
            <% end %>
          </p>
        </div>

        <.form
          for={@form}
          id="login_form_password"
          action={~p"/users/log-in"}
          phx-submit="submit_password"
          phx-trigger-action={@trigger_submit}
        >
          <%= if @token do %>
            <input type="hidden" name="user[token]" value={@token} />
            <input :if={@token_action} type="hidden" name="_action" value={@token_action} />
            <.button class="hidden">Continue</.button>
          <% else %>
            <.input
              readonly={!!(@current_scope && @current_scope.user)}
              field={@form[:email]}
              type="email"
              label="Email"
              autocomplete="username"
              spellcheck="false"
              required
              phx-mounted={JS.focus()}
            />
            <.input
              field={@form[:password]}
              type="password"
              label="Password"
              autocomplete="current-password"
              spellcheck="false"
              required
            />
            <.button
              class="mt-4 w-full cursor-pointer rounded-lg bg-[#F2B900] px-4 py-2.5 text-sm font-bold text-[#172D52] shadow-sm transition hover:bg-[#dfaa00]"
              name={@form[:remember_me].name}
              value="true"
            >
              Log in and stay logged in <span aria-hidden="true">→</span>
            </.button>
            <.button class="mt-2 w-full cursor-pointer rounded-lg border border-[#172D52] px-4 py-2.5 text-sm font-semibold text-[#172D52] transition hover:bg-[#172D52]/5 dark:border-slate-300 dark:text-slate-100 dark:hover:bg-white/10">
              Log in only this time
            </.button>
          <% end %>
        </.form>
        <div class="mt-8 border-t border-[#172D52]/10 pt-6 dark:border-white/10">
          <h2 class="text-sm font-bold text-[#172D52] dark:text-white">Log in with email</h2>
          <.form
            for={@magic_form}
            id="login_form_magic"
            phx-submit="send_magic_link"
            class="mt-3 space-y-3"
          >
            <.input
              field={@magic_form[:email]}
              id="login_form_magic_email"
              type="email"
              label="Email address"
              autocomplete="email"
              required
            />
            <.button class="w-full rounded-lg border border-[#172D52]/20 px-4 py-2.5 text-sm font-semibold text-[#172D52] transition hover:bg-[#172D52]/5 dark:border-white/20 dark:text-white dark:hover:bg-white/10">
              Send log in link
            </.button>
          </.form>
        </div>
      </div>
    </Layouts.app>
    """
  end

  @impl true
  def mount(params, _session, socket) do
    email =
      Phoenix.Flash.get(socket.assigns.flash, :email) ||
        get_in(socket.assigns, [:current_scope, Access.key(:user), Access.key(:email)])

    form = to_form(%{"email" => email}, as: "user")
    magic_form = to_form(%{"email" => email}, as: "user")

    token = Map.get(params, "token")

    {:ok,
     assign(socket,
       form: form,
       magic_form: magic_form,
       token: token,
       token_action: Map.get(params, "_action"),
       trigger_submit: not is_nil(token)
     )}
  end

  @impl true
  def handle_event("submit_password", _params, socket) do
    {:noreply, assign(socket, :trigger_submit, true)}
  end

  def handle_event("send_magic_link", %{"user" => %{"email" => email}}, socket)
      when is_binary(email) do
    case Accounts.get_user_by_email(email) do
      nil ->
        {:noreply,
         socket
         |> put_flash(
           :info,
           "If your email is in our system, you will receive instructions shortly."
         )
         |> push_navigate(to: ~p"/users/log-in")}

      user ->
        case Accounts.deliver_login_instructions(user, &login_url(user, &1)) do
          {:ok, _email} ->
            {:noreply,
             socket
             |> put_flash(
               :info,
               "If your email is in our system, you will receive instructions shortly."
             )
             |> push_navigate(to: ~p"/users/log-in")}

          {:error, reason} ->
            {:noreply,
             put_flash(socket, :error, "Unable to send login instructions: #{inspect(reason)}.")}
        end
    end
  end

  def handle_event("send_magic_link", _params, socket) do
    {:noreply, put_flash(socket, :error, "Enter a valid email address.")}
  end

  defp login_url(%{confirmed_at: nil}, token) do
    url(~p"/users/log-in?token=#{token}&_action=confirmed")
  end

  defp login_url(_user, token), do: url(~p"/users/log-in?token=#{token}")
end

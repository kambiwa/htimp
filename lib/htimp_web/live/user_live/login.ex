defmodule HtimpWeb.UserLive.Login do
  use HtimpWeb, :live_view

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
          :let={f}
          for={@form}
          id="login_form_password"
          action={~p"/users/log-in"}
          phx-submit="submit_password"
          phx-trigger-action={@trigger_submit}
        >
          <.input
            readonly={!!(@current_scope && @current_scope.user)}
            field={f[:email]}
            type="email"
            label="Email"
            autocomplete="username"
            spellcheck="false"
            required
            phx-mounted={JS.focus()}
          />
          <.input
            field={f[:password]}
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
        </.form>
      </div>
    </Layouts.app>
    """
  end

  @impl true
  def mount(_params, _session, socket) do
    email =
      Phoenix.Flash.get(socket.assigns.flash, :email) ||
        get_in(socket.assigns, [:current_scope, Access.key(:user), Access.key(:email)])

    form = to_form(%{"email" => email}, as: "user")

    {:ok, assign(socket, form: form, trigger_submit: false)}
  end

  @impl true
  def handle_event("submit_password", _params, socket) do
    {:noreply, assign(socket, :trigger_submit, true)}
  end
end

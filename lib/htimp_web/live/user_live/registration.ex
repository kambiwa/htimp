defmodule HtimpWeb.UserLive.Registration do
  use HtimpWeb, :live_view

  alias Htimp.Accounts
  alias Htimp.Accounts.User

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
            Create an account
          </h1>
          <p class="mt-2 text-sm text-slate-500 dark:text-slate-400">
            Already registered?
            <.link
              navigate={~p"/users/log-in"}
              class="font-semibold text-[#8A6A00] hover:underline dark:text-[#F2B900]"
            >
              Log in
            </.link>
          </p>
        </div>

        <.form for={@form} id="registration_form" phx-submit="save" phx-change="validate">
          <.input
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
            autocomplete="new-password"
            spellcheck="false"
            required
          />
          <.input
            field={@form[:password_confirmation]}
            type="password"
            label="Confirm password"
            autocomplete="new-password"
            spellcheck="false"
            required
          />

          <.button
            phx-disable-with="Creating account..."
            class="mt-4 w-full cursor-pointer rounded-lg bg-[#F2B900] px-4 py-2.5 text-sm font-bold text-[#172D52] shadow-sm transition hover:bg-[#dfaa00]"
          >
            Create account
          </.button>
        </.form>
      </div>
    </Layouts.app>
    """
  end

  @impl true
  def mount(_params, _session, %{assigns: %{current_scope: %{user: user}}} = socket)
      when not is_nil(user) do
    {:ok, redirect(socket, to: HtimpWeb.UserAuth.signed_in_path(socket))}
  end

  def mount(_params, _session, socket) do
    changeset = Accounts.change_user_registration(%User{})

    {:ok, assign_form(socket, changeset), temporary_assigns: [form: nil]}
  end

  @impl true
  def handle_event("save", %{"user" => user_params}, socket) do
    case Accounts.register_user(user_params) do
      {:ok, user} ->
        {:noreply,
         socket
         |> put_flash(:info, "Account created. You can now log in.")
         |> put_flash(:email, user.email)
         |> push_navigate(to: ~p"/users/log-in")}

      {:error, %Ecto.Changeset{} = changeset} ->
        {:noreply, assign_form(socket, changeset)}
    end
  end

  def handle_event("validate", %{"user" => user_params}, socket) do
    changeset = Accounts.change_user_registration(%User{}, user_params)
    {:noreply, assign_form(socket, Map.put(changeset, :action, :validate))}
  end

  defp assign_form(socket, %Ecto.Changeset{} = changeset) do
    form = to_form(changeset, as: "user")
    assign(socket, form: form)
  end
end

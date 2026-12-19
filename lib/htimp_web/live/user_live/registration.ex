defmodule HtimpWeb.UserLive.Registration do
  use HtimpWeb, :live_view

  alias Htimp.Accounts
  alias Htimp.Accounts.User
  alias Htimp.Context.Admissions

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

        <div
          :if={@application}
          class="mb-6 rounded-xl bg-[#F1F0EB] p-4 text-sm text-[#172D52] dark:bg-[#0B1424] dark:text-slate-200"
        >
          <p class="font-bold">Complete your student registration</p>
          <p class="mt-1">
            {@application.programme} · {@application.intake} · Reference {@application.reference}
          </p>
        </div>

        <p
          :if={@registration_error}
          id="registration-error"
          class="mb-4 text-sm font-semibold text-red-600"
        >
          {@registration_error}
        </p>

        <div
          :if={@account_exists?}
          id="registration-existing-account"
          class="text-sm text-slate-600 dark:text-slate-300"
        >
          <p>
            An account already exists for this application email. Log in to link it and finish registration.
          </p>
          <.link
            navigate={~p"/student/registration?token=#{@registration_token}"}
            class="mt-4 inline-flex rounded-xl bg-[#F2B900] px-5 py-3 font-bold text-[#172D52]"
          >
            Continue to log in
          </.link>
        </div>

        <.form
          :if={!@account_exists? && (is_nil(@registration_token) || @application)}
          for={@form}
          id="registration_form"
          phx-submit="save"
          phx-change="validate"
        >
          <.input
            field={@form[:email]}
            type="email"
            label="Email"
            autocomplete="username"
            spellcheck="false"
            required
            readonly={@application != nil}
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
  def mount(%{"token" => token}, _session, %{assigns: %{current_scope: %{user: user}}} = socket)
      when not is_nil(user) do
    {:ok, redirect(socket, to: ~p"/student/registration?token=#{token}")}
  end

  def mount(_params, _session, %{assigns: %{current_scope: %{user: user}}} = socket)
      when not is_nil(user) do
    {:ok, redirect(socket, to: HtimpWeb.UserAuth.signed_in_path(socket))}
  end

  def mount(params, _session, socket) do
    token = Map.get(params, "token")
    application = if token, do: Admissions.registration_application(token)

    changeset =
      if application do
        Accounts.change_user_registration(%User{}, %{"email" => application.email})
      else
        Accounts.change_user_registration(%User{})
      end

    {:ok,
     socket
     |> assign(
       application: application,
       registration_token: token,
       account_exists?: application && application.account_exists?,
       registration_error:
         if(token && is_nil(application),
           do: "This student registration link is invalid or has expired.",
           else: nil
         )
     )
     |> assign_form(changeset), temporary_assigns: [form: nil]}
  end

  @impl true
  def handle_event("save", %{"user" => user_params}, socket) do
    if socket.assigns.registration_token do
      case Admissions.complete_student_registration(
             nil,
             socket.assigns.registration_token,
             user_params
           ) do
        {:ok, _student} ->
          {:noreply,
           socket
           |> put_flash(
             :info,
             "Student account and registration created. Log in to open your portal."
           )
           |> put_flash(:email, socket.assigns.application.email)
           |> push_navigate(to: ~p"/users/log-in")}

        {:error, %Ecto.Changeset{} = changeset} ->
          {:noreply, assign_form(socket, changeset)}

        {:error, :account_exists} ->
          {:noreply,
           assign(socket,
             account_exists?: true,
             registration_error: "An account already exists for this email. Log in to continue."
           )}

        {:error, reason} ->
          {:noreply,
           assign(socket,
             registration_error: "Unable to complete registration: #{inspect(reason)}."
           )}
      end
    else
      case Accounts.register_user(user_params) do
        {:ok, user} ->
          case Accounts.deliver_login_instructions(user, fn token ->
                 url(~p"/users/log-in?token=#{token}&_action=confirmed")
               end) do
            {:ok, _email} ->
              {:noreply,
               socket
               |> put_flash(
                 :info,
                 "An email was sent to #{user.email}, please access it to confirm your account."
               )
               |> put_flash(:email, user.email)
               |> push_navigate(to: ~p"/users/log-in")}

            {:error, reason} ->
              {:noreply,
               put_flash(
                 socket,
                 :error,
                 "Account created, but the confirmation email could not be sent: #{inspect(reason)}."
               )}
          end

        {:error, %Ecto.Changeset{} = changeset} ->
          {:noreply, assign_form(socket, changeset)}
      end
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

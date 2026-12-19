defmodule HtimpWeb.UserLive.Settings do
  use HtimpWeb, :live_view

  alias Htimp.Accounts
  alias Htimp.Finance

  @impl true
  def render(assigns) do
    ~H"""
    <%= if @student_account? do %>
      <Layouts.app
        flash={@flash}
        current_scope={@current_scope}
        student_page={:settings}
        student_name={@student_name}
      >
        <.settings_content
          profile_form={@profile_form}
          email_form={@email_form}
          password_form={@password_form}
          current_email={@current_email}
          trigger_submit={@trigger_submit}
        />
      </Layouts.app>
    <% else %>
      <Layouts.admin_app
        flash={@flash}
        page_title="Account settings"
        current_page={:account_settings}
        current_scope={@current_scope}
        user_name={@user_name}
        user_role="Institutional account"
      >
        <.settings_content
          profile_form={@profile_form}
          email_form={@email_form}
          password_form={@password_form}
          current_email={@current_email}
          trigger_submit={@trigger_submit}
        />
      </Layouts.admin_app>
    <% end %>
    """
  end

  attr :profile_form, :any, required: true
  attr :email_form, :any, required: true
  attr :password_form, :any, required: true
  attr :current_email, :string, required: true
  attr :trigger_submit, :boolean, required: true

  def settings_content(assigns) do
    ~H"""
    <div id="account-settings" class="space-y-5">
      <header class="rounded-2xl bg-[#172D52] px-6 py-6 text-white shadow-lg">
        <p class="text-xs font-bold uppercase tracking-[0.18em] text-[#F2B900]">
          Account
        </p>
        <h1 class="mt-2 text-2xl font-extrabold tracking-tight">Account settings</h1>
        <p class="mt-2 text-sm leading-6 text-white/70">
          Keep your personal details and sign-in information up to date.
        </p>
      </header>

      <section
        id="profile-settings"
        class="rounded-2xl border border-[#172D52]/10 bg-white p-5 shadow-sm dark:border-white/10 dark:bg-[#111E35] sm:p-6"
      >
        <div class="mb-5">
          <h2 class="text-lg font-extrabold text-[#172D52] dark:text-white">Profile details</h2>
          <p class="mt-1 text-sm text-slate-500 dark:text-slate-400">
            Update the name and phone number associated with your account.
          </p>
        </div>

        <.form
          for={@profile_form}
          id="profile_form"
          phx-submit="update_profile"
          phx-change="validate_profile"
          class="space-y-1"
        >
          <div class="grid gap-1 sm:grid-cols-2 sm:gap-4">
            <.input
              field={@profile_form[:first_name]}
              label="First name"
              autocomplete="given-name"
              required
            />
            <.input
              field={@profile_form[:last_name]}
              label="Last name"
              autocomplete="family-name"
              required
            />
          </div>
          <.input
            field={@profile_form[:phone_no]}
            type="tel"
            label="Phone number"
            autocomplete="tel"
          />
          <.button
            id="save-profile-button"
            variant="primary"
            phx-disable-with="Saving..."
            class="mt-3"
          >
            Save profile
          </.button>
        </.form>
      </section>

      <section class="rounded-2xl border border-[#172D52]/10 bg-white p-5 shadow-sm dark:border-white/10 dark:bg-[#111E35] sm:p-6">
        <div class="mb-5">
          <h2 class="text-lg font-extrabold text-[#172D52] dark:text-white">Email address</h2>
          <p class="mt-1 text-sm text-slate-500 dark:text-slate-400">
            A confirmation link will be sent before your email address changes.
          </p>
        </div>

        <.form
          for={@email_form}
          id="email_form"
          phx-submit="update_email"
          phx-change="validate_email"
        >
          <.input
            field={@email_form[:email]}
            type="email"
            label="Email"
            autocomplete="username"
            spellcheck="false"
            required
          />
          <.button id="save-email-button" variant="primary" phx-disable-with="Sending link...">
            Change Email
          </.button>
        </.form>
      </section>

      <section class="rounded-2xl border border-[#172D52]/10 bg-white p-5 shadow-sm dark:border-white/10 dark:bg-[#111E35] sm:p-6">
        <div class="mb-5">
          <h2 class="text-lg font-extrabold text-[#172D52] dark:text-white">Password</h2>
          <p class="mt-1 text-sm text-slate-500 dark:text-slate-400">
            Choose a strong password that you do not use elsewhere.
          </p>
        </div>

        <.form
          for={@password_form}
          id="password_form"
          action={~p"/users/update-password"}
          method="post"
          phx-change="validate_password"
          phx-submit="update_password"
          phx-trigger-action={@trigger_submit}
        >
          <input
            name={@password_form[:email].name}
            type="hidden"
            id="hidden_user_email"
            spellcheck="false"
            value={@current_email}
          />
          <.input
            field={@password_form[:password]}
            type="password"
            label="New password"
            autocomplete="new-password"
            spellcheck="false"
            required
          />
          <.input
            field={@password_form[:password_confirmation]}
            type="password"
            label="Confirm new password"
            autocomplete="new-password"
            spellcheck="false"
          />
          <.button
            id="save-password-button"
            variant="primary"
            phx-disable-with="Saving..."
          >
            Save Password
          </.button>
        </.form>
      </section>
    </div>
    """
  end

  @impl true
  def mount(%{"token" => token}, _session, socket) do
    socket =
      case Accounts.update_user_email(socket.assigns.current_scope.user, token) do
        {:ok, _user} ->
          put_flash(socket, :info, "Email changed successfully.")

        {:error, _} ->
          put_flash(socket, :error, "Email change link is invalid or it has expired.")
      end

    {:ok, push_navigate(socket, to: ~p"/users/settings")}
  end

  def mount(_params, _session, socket) do
    user = socket.assigns.current_scope.user
    email_changeset = Accounts.change_user_email(user, %{}, validate_unique: false)
    password_changeset = Accounts.change_user_password(user, %{}, hash_password: false)
    profile_changeset = Accounts.change_user_profile(socket.assigns.current_scope)
    student_account? = Finance.student_account?(socket.assigns.current_scope)

    student_name =
      [user.first_name, user.last_name]
      |> Enum.reject(&is_nil/1)
      |> Enum.join(" ")
      |> case do
        "" -> user.email
        name -> name
      end

    socket =
      socket
      |> assign(:current_email, user.email)
      |> assign(:email_form, to_form(email_changeset))
      |> assign(:password_form, to_form(password_changeset))
      |> assign(:profile_form, to_form(profile_changeset))
      |> assign(:student_account?, student_account?)
      |> assign(:student_name, student_name)
      |> assign(:user_name, user.email)
      |> assign(:trigger_submit, false)

    {:ok, socket}
  end

  @impl true
  def handle_event("validate_profile", %{"user" => user_params}, socket) do
    profile_form =
      socket.assigns.current_scope
      |> Accounts.change_user_profile(user_params)
      |> Map.put(:action, :validate)
      |> to_form()

    {:noreply, assign(socket, profile_form: profile_form)}
  end

  def handle_event("update_profile", %{"user" => user_params}, socket) do
    if Accounts.sudo_mode?(socket.assigns.current_scope.user) do
      case Accounts.update_user_profile(socket.assigns.current_scope, user_params) do
        {:ok, user} ->
          scope = %{socket.assigns.current_scope | user: user}

          {:noreply,
           socket
           |> assign(
             current_scope: scope,
             profile_form: to_form(Accounts.change_user_profile(scope))
           )
           |> put_flash(:info, "Profile details saved.")}

        {:error, %Ecto.Changeset{} = changeset} ->
          {:noreply, assign(socket, profile_form: to_form(changeset, action: :insert))}
      end
    else
      {:noreply, redirect(socket, to: ~p"/users/settings/reauthenticate")}
    end
  end

  @impl true
  def handle_event("validate_email", params, socket) do
    %{"user" => user_params} = params

    email_form =
      socket.assigns.current_scope.user
      |> Accounts.change_user_email(user_params, validate_unique: false)
      |> Map.put(:action, :validate)
      |> to_form()

    {:noreply, assign(socket, email_form: email_form)}
  end

  def handle_event("update_email", params, socket) do
    %{"user" => user_params} = params
    user = socket.assigns.current_scope.user

    if Accounts.sudo_mode?(user) do
      case Accounts.change_user_email(user, user_params) do
        %{valid?: true} = changeset ->
          Accounts.deliver_user_update_email_instructions(
            Ecto.Changeset.apply_action!(changeset, :insert),
            user.email,
            &url(~p"/users/settings/confirm-email/#{&1}")
          )

          info = "A link to confirm your email change has been sent to the new address."
          {:noreply, socket |> put_flash(:info, info)}

        changeset ->
          {:noreply, assign(socket, :email_form, to_form(changeset, action: :insert))}
      end
    else
      {:noreply, redirect(socket, to: ~p"/users/settings/reauthenticate")}
    end
  end

  def handle_event("validate_password", params, socket) do
    %{"user" => user_params} = params

    password_form =
      socket.assigns.current_scope.user
      |> Accounts.change_user_password(user_params, hash_password: false)
      |> Map.put(:action, :validate)
      |> to_form()

    {:noreply, assign(socket, password_form: password_form)}
  end

  def handle_event("update_password", params, socket) do
    %{"user" => user_params} = params
    user = socket.assigns.current_scope.user

    if Accounts.sudo_mode?(user) do
      case Accounts.change_user_password(user, user_params) do
        %{valid?: true} = changeset ->
          {:noreply, assign(socket, trigger_submit: true, password_form: to_form(changeset))}

        changeset ->
          {:noreply, assign(socket, password_form: to_form(changeset, action: :insert))}
      end
    else
      {:noreply, redirect(socket, to: ~p"/users/settings/reauthenticate")}
    end
  end
end

defmodule HtimpWeb.Unauth.Admissions.Respond do
  use HtimpWeb, :live_view

  alias Htimp.Context.Admissions

  @impl true
  def mount(%{"token" => token}, _session, socket) do
    {:ok,
     socket
     |> assign_new(:current_scope, fn -> nil end)
     |> assign(
       page_title: "Respond to admission offer",
       token: token,
       applicant: Admissions.get_offer_by_token(token)
     )}
  end

  def mount(_params, _session, socket) do
    {:ok,
     socket
     |> assign_new(:current_scope, fn -> nil end)
     |> assign(page_title: "Respond to admission offer", token: nil, applicant: nil)}
  end

  @impl true
  def handle_event("respond", %{"decision" => decision}, %{assigns: %{token: token}} = socket) do
    case Admissions.respond_to_offer(token, decision) do
      {:ok, %{decision: :accepted, registration_token: registration_token}} ->
        registration_url = Admissions.student_registration_url(registration_token)

        socket =
          case Admissions.send_student_registration_instructions(
                 socket.assigns.applicant.email,
                 registration_url
               ) do
            {:ok, _email} ->
              put_flash(socket, :info, "Offer accepted. Continue to create your student account.")

            {:error, reason} ->
              put_flash(
                socket,
                :error,
                "Offer accepted, but the follow-up email could not be sent: #{inspect(reason)}."
              )
          end

        {:noreply, push_navigate(socket, to: ~p"/users/register?token=#{registration_token}")}

      {:ok, %{decision: :declined}} ->
        {:noreply,
         socket
         |> assign(applicant: nil)
         |> put_flash(:info, "You declined the admission offer.")}

      {:error, reason} ->
        {:noreply,
         socket
         |> assign(applicant: nil)
         |> put_flash(:error, "This offer link is invalid or has expired: #{inspect(reason)}.")}
    end
  end

  @impl true
  def render(assigns) do
    ~H"""
    <Layouts.unauth_app flash={@flash} current_scope={@current_scope} current_page={:admissions}>
      <section class="mx-auto max-w-2xl px-4 py-16 sm:px-6">
        <div
          :if={@applicant}
          id="offer-response"
          class="rounded-3xl border border-[#172D52]/10 bg-white p-8 shadow-lg dark:border-white/10 dark:bg-[#111E35]"
        >
          <p class="text-xs font-bold uppercase tracking-[0.2em] text-[#8A6A00] dark:text-[#F2B900]">
            Admission offer
          </p>
          <h1 class="mt-3 text-3xl font-extrabold text-[#172D52] dark:text-white">
            Hello {@applicant.first_name}
          </h1>
          <p class="mt-3 text-sm leading-6 text-slate-600 dark:text-slate-300">
            You have been offered a place in {@applicant.programme} for the {@applicant.intake} intake.
            Choose whether to accept or decline. This secure link can only be used once.
          </p>
          <p class="mt-4 font-mono text-sm text-slate-500 dark:text-slate-400">
            Application reference: {@applicant.reference}
          </p>
          <div class="mt-8 flex flex-col gap-3 sm:flex-row">
            <button
              id="accept-offer"
              type="button"
              phx-click="respond"
              phx-value-decision="accept"
              phx-disable-with="Accepting..."
              class="flex-1 rounded-xl bg-[#F2B900] px-5 py-3 text-sm font-bold text-[#172D52] transition hover:-translate-y-0.5"
            >
              Accept offer
            </button>
            <button
              id="decline-offer"
              type="button"
              phx-click="respond"
              phx-value-decision="decline"
              phx-disable-with="Declining..."
              class="flex-1 rounded-xl border border-[#172D52]/20 px-5 py-3 text-sm font-bold text-[#172D52] transition hover:bg-[#172D52]/5 dark:border-white/20 dark:text-white dark:hover:bg-white/10"
            >
              Decline offer
            </button>
          </div>
        </div>

        <div
          :if={!@applicant}
          id="offer-expired"
          class="rounded-3xl border border-[#172D52]/10 bg-white p-8 shadow-lg dark:border-white/10 dark:bg-[#111E35]"
        >
          <h1 class="text-2xl font-extrabold text-[#172D52] dark:text-white">
            Offer link unavailable
          </h1>
          <p class="mt-3 text-sm leading-6 text-slate-600 dark:text-slate-300">
            This link is invalid, expired, or has already been used. Contact admissions if you need help.
          </p>
        </div>
      </section>
    </Layouts.unauth_app>
    """
  end
end

defmodule HtimpWeb.Unauth.Admissions.Track do
  use HtimpWeb, :live_view

  alias Htimp.Admissions.Applicant
  alias Htimp.Context.Admissions

  # The stages an application moves through. `more_info_needed` and the two
  # outcomes are shown separately below the timeline.
  @timeline [
    {"submitted", "Received", "We have your application."},
    {"under_review", "Under review", "The admissions office is checking it."},
    {"decision", "Decision", "Accept an offer to continue."},
    {"registered", "Student registration", "Your student record and enrolment are ready."}
  ]

  @impl true
  def mount(_params, _session, socket) do
    {:ok,
     socket
     |> assign_new(:current_scope, fn -> nil end)
     |> assign(
       page_title: "Track your application",
       timeline: @timeline,
       form: to_form(%{"reference" => "", "email" => ""}, as: :lookup),
       applicant: nil,
       not_found: false
     )}
  end

  @impl true
  def handle_event(
        "lookup",
        %{"lookup" => %{"reference" => ref, "email" => email} = params},
        socket
      ) do
    applicant = Admissions.get_for_tracking(ref, email)

    {:noreply,
     assign(socket,
       form: to_form(params, as: :lookup),
       applicant: applicant,
       not_found: is_nil(applicant)
     )}
  end

  def handle_event("reset", _params, socket) do
    {:noreply,
     assign(socket,
       applicant: nil,
       not_found: false,
       form: to_form(%{"reference" => "", "email" => ""}, as: :lookup)
     )}
  end

  # How far along the timeline an application is (0-based index of current stage).
  def stage_index("submitted"), do: 0
  def stage_index("under_review"), do: 1
  def stage_index("more_info_needed"), do: 1
  def stage_index("registered"), do: 3
  def stage_index(_decided), do: 2

  def status_label(status), do: Admissions.status_label(status)
  def programme_name(id), do: Applicant.programme_name(Admissions.programmes(), id)
end

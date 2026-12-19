defmodule HtimpWeb.Unauth.Home.Index do
  use HtimpWeb, :live_view

  # Source: General Nursing Council of Zambia, approved training institutions.
  @programmes [
    %{
      name: "Diploma in Nursing",
      duration: "3 years",
      icon: "hero-heart",
      text:
        "Build the knowledge, clinical skill and compassion at the centre of nursing practice."
    },
    %{
      name: "Diploma in Midwifery",
      duration: "3 years",
      icon: "hero-sparkles",
      text: "Prepare to care for mothers and newborns through pregnancy, birth and beyond."
    },
    %{
      name: "Diploma in Public Health Nursing",
      duration: "3 years",
      icon: "hero-globe-alt",
      text: "Take nursing into communities, with a focus on prevention and health promotion."
    },
    %{
      name: "Certificate to Diploma in Nursing",
      duration: "1 year · Abridged",
      icon: "hero-arrow-trending-up",
      text: "An upgrading route for certificate nurses ready to take the next step."
    }
  ]

  @training [
    %{title: "Learn", text: "Study the theory that supports safe, evidence-based care."},
    %{title: "Practise", text: "Rehearse procedures and build confidence before the ward."},
    %{title: "Place", text: "Apply your learning with patients during clinical placements."},
    %{title: "Prove", text: "Record your competencies and have them signed off."}
  ]

  @admissions [
    %{title: "Choose a programme", text: "Find the diploma or upgrading route that fits you."},
    %{
      title: "Check requirements",
      text: "Confirm entry requirements and intake dates with the college."
    },
    %{
      title: "Submit your application",
      text: "Send your documents as the admissions office directs."
    }
  ]

  @impl true
  def mount(_params, _session, socket) do
    {:ok,
     socket
     |> assign_new(:current_scope, fn -> nil end)
     |> assign(
       page_title: "Home",
       programmes: @programmes,
       training: @training,
       admissions: @admissions,
       # Add %{date: "...", title: "...", text: "..."} maps here to publish news.
       announcements: []
     )}
  end
end

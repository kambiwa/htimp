defmodule HtimpWeb.Student.Portal.Index do
  use HtimpWeb, :live_view

  alias Htimp.Finance

  @pages %{
    academics: %{
      title: "Academics",
      eyebrow: "Learning",
      message: "Your courses, timetable, and results will be available here."
    },
    resources: %{
      title: "Resources",
      eyebrow: "Study materials",
      message: "Course materials and student documents will be available here."
    },
    announcements: %{
      title: "Announcements",
      eyebrow: "Campus updates",
      message: "Important student announcements will appear here."
    },
    settings: %{
      title: "Student settings",
      eyebrow: "Preferences",
      message: "Student portal preferences will be available here."
    }
  }

  @impl true
  def mount(_params, _session, socket) do
    case Finance.student_dashboard(socket.assigns.current_scope) do
      {:ok, dashboard} ->
        {:ok,
         assign(socket,
           student_name: "#{dashboard.student.first_name} #{dashboard.student.last_name}"
         )}

      {:error, _reason} ->
        {:ok,
         socket
         |> put_flash(:error, "You do not have access to the student portal.")
         |> redirect(to: ~p"/")}
    end
  end

  @impl true
  def handle_params(_params, _uri, socket) do
    page = Map.fetch!(@pages, socket.assigns.live_action)

    {:noreply,
     assign(socket,
       student_page: socket.assigns.live_action,
       page_title: page.title,
       page_eyebrow: page.eyebrow,
       page_message: page.message
     )}
  end
end

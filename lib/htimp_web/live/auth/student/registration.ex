defmodule HtimpWeb.Student.Registration do
  use HtimpWeb, :live_view

  alias Htimp.Context.Admissions

  @impl true
  def render(assigns) do
    ~H"""
    <Layouts.app flash={@flash} current_scope={@current_scope}>
      <div class="mx-auto max-w-xl px-4 py-16 text-center">
        <p class="text-sm text-slate-600 dark:text-slate-300">Finalizing student registration...</p>
      </div>
    </Layouts.app>
    """
  end

  @impl true
  def mount(%{"token" => token}, _session, socket) do
    case Admissions.complete_student_registration(socket.assigns.current_scope, token) do
      {:ok, student} ->
        {:ok,
         socket
         |> put_flash(
           :info,
           "Student registration complete. Your student number is #{student.student_no}."
         )
         |> redirect(to: ~p"/student/dashboard")}

      {:error, reason} ->
        {:ok,
         socket
         |> put_flash(:error, "Unable to complete student registration: #{inspect(reason)}.")
         |> redirect(to: ~p"/")}
    end
  end

  def mount(_params, _session, socket) do
    {:ok,
     socket
     |> put_flash(:error, "A valid registration link is required.")
     |> redirect(to: ~p"/")}
  end
end

defmodule HtimpWeb.AdmissionsStaff do
  @moduledoc """
  Who may review applications.

  DEFAULT DENY. Students also sign in to this site, so being logged in must NOT be
  enough. Add the admissions officers' emails in config/runtime.exs, e.g.

      config :htimp, :admissions_staff_emails, ["registrar@example.org"]

  Swap this for a real role check if your users table has roles.
  """

  def staff?(%{user: %{email: email}}) when is_binary(email) do
    String.downcase(email) in Enum.map(emails(), &String.downcase/1)
  end

  def staff?(_), do: false

  defp emails, do: Application.get_env(:htimp, :admissions_staff_emails, [])
end

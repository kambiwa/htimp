defmodule HtimpWeb.Admin.DashboardTest do
  use HtimpWeb.ConnCase, async: true

  import Phoenix.LiveViewTest
  import Htimp.AccountsFixtures

  test "renders the dashboard for an authenticated user", %{conn: conn} do
    {:ok, user} =
      Htimp.Accounts.register_user(valid_user_attributes(password: valid_user_password()))

    conn = log_in_user(conn, user)
    {:ok, view, _html} = live(conn, ~p"/admin/dashboard")

    assert has_element?(view, "#dashboard-overview")
    assert has_element?(view, "#dashboard-user-email")
    assert has_element?(view, "#metric-applications")
    assert has_element?(view, "#metric-students")
    assert has_element?(view, "#recent-applications")
  end
end

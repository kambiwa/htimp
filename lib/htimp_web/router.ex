defmodule HtimpWeb.Router do
  use HtimpWeb, :router

  import HtimpWeb.UserAuth

  pipeline :browser do
    plug :accepts, ["html"]
    plug :fetch_session
    plug :fetch_live_flash
    plug :put_root_layout, html: {HtimpWeb.Layouts, :root}
    plug :protect_from_forgery
    plug :put_secure_browser_headers
    plug :fetch_current_scope_for_user
  end

  pipeline :api do
    plug :accepts, ["json"]
  end

  scope "/", HtimpWeb do
    pipe_through :browser

    live_session :current_user,
      on_mount: [{HtimpWeb.UserAuth, :mount_current_scope}] do
      live "/", Unauth.Home.Index, :home
      live "/programmes", Unauth.Programs.Index, :index
      live "/admissions", Unauth.Admissions.Index, :index
      live "/admissions/respond", Unauth.Admissions.Respond, :show
      live "/users/register", UserLive.Registration, :new
      live "/users/log-in", UserLive.Login, :new
      live "/admissions/track", Unauth.Admissions.Track, :index
    end

    post "/users/log-in", UserSessionController, :create
    delete "/users/log-out", UserSessionController, :delete
  end

  # Other scopes may use custom stacks.
  # scope "/api", HtimpWeb do
  #   pipe_through :api
  # end

  # Enable LiveDashboard and Swoosh mailbox preview in development
  if Application.compile_env(:htimp, :dev_routes) do
    # If you want to use the LiveDashboard in production, you should put
    # it behind authentication and allow only admins to access it.
    # If your application does not have an admins-only section yet,
    # you can use Plug.BasicAuth to set up some basic authentication
    # as long as you are also using SSL (which you should anyway).
    import Phoenix.LiveDashboard.Router

    scope "/dev" do
      pipe_through :browser

      live_dashboard "/dashboard", metrics: HtimpWeb.Telemetry
      forward "/mailbox", Plug.Swoosh.MailboxPreview
    end
  end

  ## Authentication routes

  scope "/", HtimpWeb do
    pipe_through [:browser, :require_authenticated_user]

    live_session :require_authenticated_user,
      on_mount: [{HtimpWeb.UserAuth, :require_authenticated}] do
      live "/admin/dashboard", Admin.Dashboard.Index, :index
      live "/admin/admissions", Admin.Admissions.Index, :index
      live "/admin/students", Admin.Students.Index, :index
      live "/admin/finance", Admin.Finance.Index, :index
      live "/admin/users", Admin.Users.Index, :index
      live "/student/dashboard", Student.Dashboard.Index, :index
      live "/student/registration", Student.Registration, :new
      live "/student/finance", Student.Finance.Index, :index
      live "/student/academics", Student.Portal.Index, :academics
      live "/student/resources", Student.Portal.Index, :resources
      live "/student/announcements", Student.Portal.Index, :announcements
      live "/student/Announcements", Student.Portal.Index, :announcements
      live "/student/settings", Student.Portal.Index, :settings
      live "/users/settings", UserLive.Settings, :edit
      live "/users/settings/confirm-email/:token", UserLive.Settings, :confirm_email
    end

    get "/finance/proofs/:id", FeeProofController, :show
    get "/users/settings/reauthenticate", UserSessionController, :reauthenticate
    post "/users/update-password", UserSessionController, :update_password
  end
end

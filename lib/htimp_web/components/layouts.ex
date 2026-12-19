defmodule HtimpWeb.Layouts do
  @moduledoc """
  Shared public, institutional portal, and authentication layouts for HTIMP.
  """

  use HtimpWeb, :html

  embed_templates "layouts/*"

  # ---------------------------------------------------------------------------
  # PUBLIC WEBSITE
  # ---------------------------------------------------------------------------

  attr :flash, :map, required: true
  attr :current_scope, :map, default: nil
  attr :current_page, :atom, default: nil
  attr :mobile_menu_open, :boolean, default: false
  attr :show_footer, :boolean, default: true
  attr :institution_name, :string, default: "Lewanika"
  attr :logo_path, :string, default: nil
  slot :inner_block, required: true

  def unauth_app(assigns) do
    ~H"""
    <div class="min-h-screen flex flex-col bg-[#F1F0EB] dark:bg-[#0B1424] text-[#343B46] dark:text-slate-200">
      <header class="sticky top-0 z-50 border-b border-[#172D52]/10 dark:border-white/10 bg-white/95 dark:bg-[#111E35]/95 backdrop-blur">
        <nav class="mx-auto flex min-h-20 max-w-[90rem] items-center justify-between gap-4 px-4 sm:px-6 lg:px-8">
          <.link navigate="/" class="flex shrink-0 items-center gap-3" aria-label="Home">
            <img
              :if={@logo_path}
              src={@logo_path}
              alt={@institution_name <> " logo"}
              class="h-12 w-12 object-contain"
            />
            <span class="flex flex-col leading-tight">
              <span class="text-lg font-extrabold tracking-tight text-[#172D52] dark:text-slate-100">
                {@institution_name}
              </span>
              <span class="text-[0.65rem] font-semibold uppercase tracking-[0.18em] text-[#8A6A00] dark:text-[#F2B900]">
                Nursing &amp; Midwifery
              </span>
            </span>
          </.link>

          <div class="hidden items-center gap-3 xl:flex 2xl:gap-5">
            <.nav_link href="/#home" label="Home" active={@current_page == :home} />
            <.nav_link href="/#about" label="About Us" active={@current_page == :about} />
            <.nav_link
              href="/programmes"
              label="Programmes"
              active={@current_page == :programmes}
            />
            <.nav_link
              href="/admissions"
              label="Admissions"
              active={@current_page == :admissions}
            />
            <.nav_link
              href="/#clinical-training"
              label="Clinical Training"
              active={@current_page == :clinical_training}
            />
            <.nav_link
              href="/#resources"
              label="Student Resources"
              active={@current_page == :resources}
            />
            <.nav_link href="/#news" label="News" active={@current_page == :news} />
            <.nav_link href="/#contact" label="Contact" active={@current_page == :contact} />
          </div>

          <div class="hidden shrink-0 items-center gap-2 xl:flex">
            <.theme_toggle />
            <.link
              :if={!signed_in?(@current_scope)}
              navigate="/users/log-in"
              class="rounded-lg border border-[#172D52] dark:border-slate-300 px-4 py-2.5 text-sm font-semibold text-[#172D52] dark:text-slate-100 transition hover:bg-[#172D52]/5 dark:hover:bg-white/10"
            >
              Sign In
            </.link>
            <.link
              :if={signed_in?(@current_scope)}
              navigate="/users/settings"
              class="rounded-lg border border-[#172D52] dark:border-slate-300 px-4 py-2.5 text-sm font-semibold text-[#172D52] dark:text-slate-100 transition hover:bg-[#172D52]/5 dark:hover:bg-white/10"
            >
              Account
            </.link>
            <a
              href="/#admissions"
              class="rounded-lg bg-[#F2B900] px-4 py-2.5 text-sm font-bold text-[#172D52] shadow-sm transition hover:bg-[#dfaa00]"
            >
              Apply Now
            </a>
          </div>

          <details class="group relative xl:hidden">
            <summary
              class="flex h-11 w-11 cursor-pointer list-none items-center justify-center rounded-lg border border-[#172D52]/15 dark:border-white/15 text-[#172D52] dark:text-slate-100 hover:bg-[#172D52]/5 dark:hover:bg-white/10"
              aria-label="Open navigation menu"
            >
              <.icon name="hero-bars-3" class="size-6 group-open:hidden" />
              <.icon name="hero-x-mark" class="hidden size-6 group-open:block" />
            </summary>
            <div class="absolute right-0 top-14 z-50 flex w-[min(21rem,calc(100vw-2rem))] flex-col gap-1 rounded-xl border border-[#172D52]/10 dark:border-white/10 bg-white dark:bg-[#111E35] p-4 shadow-xl">
              <.mobile_nav_link href="/#home" label="Home" />
              <.mobile_nav_link href="/#about" label="About Us" />
              <.mobile_nav_link href="/#programmes" label="Programmes" />
              <.mobile_nav_link href="/#admissions" label="Admissions" />
              <.mobile_nav_link href="/#clinical-training" label="Clinical Training" />
              <.mobile_nav_link href="/#resources" label="Student Resources" />
              <.mobile_nav_link href="/#news" label="News & Announcements" />
              <.mobile_nav_link href="/#contact" label="Contact Us" />
              <div class="mt-2 grid grid-cols-2 gap-2 border-t border-slate-100 dark:border-white/10 pt-3">
                <.link
                  :if={!signed_in?(@current_scope)}
                  navigate="/users/log-in"
                  class="rounded-lg border border-[#172D52] dark:border-slate-300 px-3 py-2.5 text-center text-sm font-semibold text-[#172D52] dark:text-slate-100"
                >
                  Sign In
                </.link>
                <.link
                  :if={signed_in?(@current_scope)}
                  navigate="/users/settings"
                  class="rounded-lg border border-[#172D52] dark:border-slate-300 px-3 py-2.5 text-center text-sm font-semibold text-[#172D52] dark:text-slate-100"
                >
                  My Account
                </.link>
                <a
                  href="/#admissions"
                  class="rounded-lg bg-[#F2B900] px-3 py-2.5 text-center text-sm font-bold text-[#172D52]"
                >
                  Apply Now
                </a>
              </div>
              <.link
                :if={signed_in?(@current_scope)}
                href="/users/log-out"
                method="delete"
                class="rounded-lg px-3 py-2.5 text-center text-sm font-semibold text-[#172D52] dark:text-slate-100"
              >
                Log out
              </.link>
              <div class="mt-2 flex items-center justify-between px-1">
                <span class="text-sm font-semibold text-[#172D52] dark:text-slate-100">Theme</span>
                <.theme_toggle />
              </div>
            </div>
          </details>
        </nav>
      </header>

      <main class="flex-1">
        <.flash_group flash={@flash} />
        {render_slot(@inner_block)}
      </main>

      <footer
        :if={@show_footer}
        class="bg-[#172D52] dark:bg-[#0F1D36] text-white"
      >
        <div class="mx-auto grid max-w-7xl gap-10 px-4 py-12 sm:px-6 md:grid-cols-2 lg:grid-cols-4 lg:px-8">
          <div class="md:col-span-2">
            <p class="text-xl font-extrabold tracking-tight">{@institution_name}</p>
            <p class="mt-1 text-xs font-semibold uppercase tracking-[0.18em] text-[#F2B900]">
              Nursing &amp; Midwifery
            </p>
            <p class="mt-4 max-w-md text-sm leading-6 text-white/70">
              Preparing learners for compassionate, competent and professional healthcare practice.
            </p>
          </div>
          <div>
            <h2 class="text-sm font-bold text-[#F2B900]">Explore</h2>
            <ul class="mt-4 space-y-2 text-sm text-white/75">
              <li><a href="/#about" class="hover:text-white">About Us</a></li>
              <li><a href="/programmes" class="hover:text-white">Programmes</a></li>
              <li><a href="/#admissions" class="hover:text-white">Admissions</a></li>
              <li><a href="/#clinical-training" class="hover:text-white">Clinical Training</a></li>
            </ul>
          </div>
          <div>
            <h2 class="text-sm font-bold text-[#F2B900]">Student Access</h2>
            <ul class="mt-4 space-y-2 text-sm text-white/75">
              <li><.link navigate="/users/log-in" class="hover:text-white">Student Portal</.link></li>
              <li><a href="/#resources" class="hover:text-white">Student Resources</a></li>
              <li><a href="/#contact" class="hover:text-white">Contact the Institution</a></li>
            </ul>
          </div>
        </div>
        <div class="border-t border-white/10">
          <div class="mx-auto flex max-w-7xl flex-col gap-2 px-4 py-5 text-xs text-white/55 sm:px-6 md:flex-row md:items-center md:justify-between lg:px-8">
            <p>© {Date.utc_today().year} {@institution_name}. All rights reserved.</p>
            <p>Healthcare Training Institution Management Platform</p>
          </div>
        </div>
      </footer>
    </div>
    """
  end

  # ---------------------------------------------------------------------------
  # INSTITUTIONAL MANAGEMENT PORTAL
  # ---------------------------------------------------------------------------

  attr :flash, :map, required: true
  attr :page_title, :string, default: "Dashboard"
  attr :current_page, :atom, default: :dashboard
  attr :current_scope, :map, default: nil
  attr :institution_name, :string, default: "Lewanika"
  attr :user_name, :string, default: "Portal User"
  attr :user_role, :string, default: "Institutional User"
  attr :logo_path, :string, default: nil
  slot :inner_block, required: true

  def admin_app(assigns) do
    page = assigns.current_page

    assigns =
      assign(assigns,
        admissions_active: page in [:admissions, :applications],
        students_active: page in [:students, :student_records],
        academics_active:
          page in [:academic_years, :programmes, :courses, :enrolments, :attendance],
        assessment_active: page in [:assessments, :results],
        clinical_active: page in [:clinical, :facilities, :rotations, :placements],
        competencies_active: page in [:competencies, :clinical_logbooks],
        finance_active: page in [:finance, :fees, :payments, :invoices],
        staff_active: page in [:staff, :departments],
        documents_active: page in [:documents, :templates],
        reports_active: page in [:reports],
        system_active: page in [:users, :roles, :settings, :audit_logs]
      )

    ~H"""
    <div class="min-h-screen bg-[#F1F0EB] dark:bg-[#0B1424] text-[#343B46] dark:text-slate-200 lg:flex">
      <input id="htimp-sidebar-toggle" type="checkbox" class="peer hidden" />

      <label
        for="htimp-sidebar-toggle"
        class="fixed inset-0 z-40 hidden bg-[#101d32]/50 peer-checked:block lg:hidden"
        aria-label="Close navigation"
      ></label>

      <aside class="fixed inset-y-0 left-0 z-50 flex w-[17rem] -translate-x-full flex-col bg-[#172D52] dark:bg-[#0F1D36] text-white transition-transform duration-200 peer-checked:translate-x-0 lg:static lg:z-auto lg:translate-x-0">
        <div class="flex min-h-20 items-center gap-3 border-b border-white/10 px-5">
          <img
            :if={@logo_path}
            src={@logo_path}
            alt={@institution_name <> " logo"}
            class="h-11 w-11 object-contain"
          />
          <div class="min-w-0">
            <p class="truncate text-base font-extrabold">{@institution_name}</p>
            <p class="text-[0.65rem] font-semibold uppercase tracking-[0.16em] text-[#F2B900]">
              HTIMP Portal
            </p>
          </div>
          <label
            for="htimp-sidebar-toggle"
            class="ml-auto cursor-pointer rounded p-1 text-white/70 hover:bg-white/10 lg:hidden"
            aria-label="Close navigation"
          >
            <.icon name="hero-x-mark" class="size-5" />
          </label>
        </div>

        <div class="border-b border-white/10 px-5 py-4">
          <p class="text-[0.65rem] font-bold uppercase tracking-[0.16em] text-white/45">
            Institution workspace
          </p>
          <p class="mt-1 truncate text-sm font-semibold text-white/90">{@institution_name}</p>
        </div>

        <nav class="flex-1 space-y-1 overflow-y-auto px-3 py-4" aria-label="Portal navigation">
          <.sidebar_link
            href="/admin/dashboard"
            icon="hero-squares-2x2"
            label="Dashboard"
            active={@current_page == :dashboard}
          />

          <p class="px-3 pb-1 pt-5 text-[0.62rem] font-bold uppercase tracking-[0.18em] text-white/40">
            Student Administration
          </p>
          <.sidebar_link
            href="/admin/admissions"
            icon="hero-inbox-arrow-down"
            label="Admissions"
            active={@admissions_active}
          />
          <.sidebar_link
            href="/admin/students"
            icon="hero-users"
            label="Students"
            active={@students_active}
          />

          <p class="px-3 pb-1 pt-5 text-[0.62rem] font-bold uppercase tracking-[0.18em] text-white/40">
            Academic Management
          </p>
          <.sidebar_link
            href="/admin/academics"
            icon="hero-academic-cap"
            label="Academics"
            active={@academics_active}
          />
          <.sidebar_link
            href="/admin/assessments"
            icon="hero-clipboard-document-check"
            label="Assessment & Results"
            active={@assessment_active}
          />
          <.sidebar_link
            href="/admin/clinical"
            icon="hero-building-office-2"
            label="Clinical Training"
            active={@clinical_active}
          />
          <.sidebar_link
            href="/admin/competencies"
            icon="hero-check-badge"
            label="Competencies"
            active={@competencies_active}
          />
          <.sidebar_link
            href="/admin/progression"
            icon="hero-chart-bar"
            label="Progression"
            active={@current_page == :progression}
          />

          <p class="px-3 pb-1 pt-5 text-[0.62rem] font-bold uppercase tracking-[0.18em] text-white/40">
            Institution Operations
          </p>
          <.sidebar_link
            href="/admin/finance"
            icon="hero-banknotes"
            label="Finance"
            active={@finance_active}
          />
          <.sidebar_link
            href="/admin/staff"
            icon="hero-briefcase"
            label="Staff"
            active={@staff_active}
          />
          <.sidebar_link
            href="/admin/documents"
            icon="hero-folder"
            label="Documents"
            active={@documents_active}
          />
          <.sidebar_link
            href="/admin/reports"
            icon="hero-chart-pie"
            label="Reports"
            active={@reports_active}
          />

          <p class="px-3 pb-1 pt-5 text-[0.62rem] font-bold uppercase tracking-[0.18em] text-white/40">
            Platform Administration
          </p>
          <.sidebar_link
            href="/admin/users"
            icon="hero-user-group"
            label="User Management"
            active={@system_active}
          />
          <.sidebar_link
            href="/admin/settings"
            icon="hero-cog-6-tooth"
            label="Settings"
            active={@current_page == :settings}
          />
          <.sidebar_link
            href="/admin/audit-logs"
            icon="hero-shield-check"
            label="Audit Logs"
            active={@current_page == :audit_logs}
          />
        </nav>

        <div class="border-t border-white/10 p-4">
          <.link
            href="/users/log-out"
            method="delete"
            class="flex items-center gap-3 rounded-lg px-3 py-2.5 text-sm font-semibold text-white/75 transition hover:bg-white/10 hover:text-white"
          >
            <.icon name="hero-arrow-left-on-rectangle" class="size-5" /> Sign out
          </.link>
          <p class="mt-3 px-3 text-[0.65rem] text-white/35">
            © {Date.utc_today().year} HTIMP
          </p>
        </div>
      </aside>

      <div class="flex min-h-screen min-w-0 flex-1 flex-col">
        <header class="sticky top-0 z-30 flex h-20 items-center gap-2 border-b border-[#172D52]/10 dark:border-white/10 bg-white/95 dark:bg-[#111E35]/95 px-4 shadow-sm backdrop-blur sm:gap-4 sm:px-6 lg:px-8">
          <label
            for="htimp-sidebar-toggle"
            class="flex h-10 w-10 cursor-pointer items-center justify-center rounded-lg border border-[#172D52]/10 dark:border-white/10 text-[#172D52] dark:text-slate-100 hover:bg-[#172D52]/5 dark:hover:bg-white/10 lg:hidden"
            aria-label="Open navigation"
          >
            <.icon name="hero-bars-3" class="size-5" />
          </label>

          <div class="min-w-0 flex-1">
            <p class="hidden text-[0.65rem] font-bold uppercase tracking-[0.16em] text-[#8A6A00] dark:text-[#F2B900] sm:block">
              Institutional Portal
            </p>
            <h1 class="truncate text-lg font-bold text-[#172D52] dark:text-slate-100">
              {@page_title}
            </h1>
          </div>

          <.theme_toggle />

          <button
            type="button"
            aria-label="Notifications"
            class="relative hidden h-10 w-10 items-center sm:flex justify-center rounded-lg text-[#172D52]/70 dark:text-slate-300 transition hover:bg-[#172D52]/5 dark:hover:bg-white/10 hover:text-[#172D52] dark:hover:text-white"
          >
            <.icon name="hero-bell" class="size-5" />
          </button>

          <div class="hidden h-9 w-px bg-[#172D52]/10 dark:bg-white/10 sm:block"></div>

          <.link navigate="/users/settings" class="flex items-center gap-3" title="Account settings">
            <div class="flex h-10 w-10 items-center justify-center rounded-full bg-[#F2B900] text-sm font-extrabold text-[#172D52]">
              {user_initials(@user_name)}
            </div>
            <div class="hidden min-w-0 sm:block">
              <p class="max-w-40 truncate text-sm font-bold text-[#172D52] dark:text-slate-100">
                {@user_name}
              </p>
              <p class="max-w-40 truncate text-xs text-slate-500 dark:text-slate-400">{@user_role}</p>
            </div>
          </.link>
        </header>

        <main class="flex-1 p-4 sm:p-6 lg:p-8">
          <.flash_group flash={@flash} />
          <div class="mx-auto w-full max-w-[1600px]">
            {render_slot(@inner_block)}
          </div>
        </main>

        <footer class="border-t border-[#172D52]/10 dark:border-white/10 bg-white dark:bg-[#111E35] px-4 py-4 text-xs text-slate-500 dark:text-slate-400 sm:px-6 lg:px-8">
          <div class="mx-auto flex max-w-[1600px] flex-col gap-1 sm:flex-row sm:items-center sm:justify-between">
            <span>HTIMP · Healthcare Training Institution Management Platform</span>
            <span>Institutional access is monitored and audited.</span>
          </div>
        </footer>
      </div>
    </div>
    """
  end

  # ---------------------------------------------------------------------------
  # AUTHENTICATION / SIMPLE PHOENIX LAYOUT
  # ---------------------------------------------------------------------------

  attr :flash, :map, required: true
  attr :current_scope, :map, default: nil
  attr :student_page, :atom, default: nil
  attr :student_name, :string, default: "Student"
  slot :inner_block, required: true

  def app(assigns) do
    ~H"""
    <%= if @student_page do %>
      <div class="min-h-screen bg-[#F1F0EB] text-[#343B46] dark:bg-[#0B1424] dark:text-slate-200 lg:flex">
        <.student_side_nav current_page={@student_page} student_name={@student_name} />

        <div class="flex min-h-screen min-w-0 flex-1 flex-col">
          <header class="sticky top-0 z-30 flex h-16 items-center gap-3 border-b border-[#172D52]/10 bg-white/95 px-4 shadow-sm backdrop-blur dark:border-white/10 dark:bg-[#111E35]/95 sm:px-6">
            <label
              for="student-side-nav-toggle"
              class="flex size-10 cursor-pointer items-center justify-center rounded-lg border border-[#172D52]/10 text-[#172D52] hover:bg-[#172D52]/5 dark:border-white/10 dark:text-slate-100 dark:hover:bg-white/10 lg:hidden"
              aria-label="Open student navigation"
            >
              <.icon name="hero-bars-3" class="size-5" />
            </label>
            <div class="min-w-0 flex-1">
              <p class="hidden text-[0.65rem] font-bold uppercase tracking-[0.16em] text-[#8A6A00] dark:text-[#F2B900] sm:block">
                Student portal
              </p>
              <h1 class="truncate text-lg font-bold text-[#172D52] dark:text-slate-100">
                {student_page_title(@student_page)}
              </h1>
            </div>
            <.theme_toggle />
            <.link
              navigate="/users/settings"
              class="hidden rounded-lg px-3 py-2 text-sm font-semibold text-[#172D52] transition hover:bg-[#172D52]/5 dark:text-slate-100 dark:hover:bg-white/10 sm:inline-flex"
            >
              Account
            </.link>
            <.link
              href="/users/log-out"
              method="delete"
              class="rounded-lg px-3 py-2 text-sm font-semibold text-[#172D52] transition hover:bg-[#172D52]/5 dark:text-slate-100 dark:hover:bg-white/10"
            >
              Sign out
            </.link>
          </header>
          <main class="flex-1 p-4 sm:p-6 lg:p-8">
            <.flash_group flash={@flash} />
            <div class="mx-auto w-full max-w-5xl">
              {render_slot(@inner_block)}
            </div>
          </main>
        </div>
      </div>
    <% else %>
      <div class="min-h-screen bg-[#F1F0EB] text-[#343B46] dark:bg-[#0B1424] dark:text-slate-200">
        <header class="border-b border-[#172D52]/10 bg-white dark:border-white/10 dark:bg-[#111E35]">
          <div class="mx-auto flex h-16 max-w-7xl items-center justify-between px-4 sm:px-6 lg:px-8">
            <.link
              navigate="/"
              class="flex items-center gap-2 font-extrabold text-[#172D52] dark:text-slate-100"
            >
              <span class="flex h-9 w-9 items-center justify-center rounded-lg bg-[#172D52] text-sm font-black text-[#F2B900] dark:bg-[#0F1D36]">
                H
              </span>
              <span>HTIMP</span>
            </.link>
            <nav
              class="flex items-center gap-3 text-sm font-semibold text-[#172D52]/70 dark:text-slate-300 sm:gap-4"
              aria-label="Account"
            >
              <%= if signed_in?(@current_scope) do %>
                <span class="hidden max-w-48 truncate md:inline">{@current_scope.user.email}</span>
                <.link navigate="/users/settings" class="hover:text-[#172D52] dark:hover:text-white">
                  Settings
                </.link>
                <.link
                  href="/users/log-out"
                  method="delete"
                  class="hover:text-[#172D52] dark:hover:text-white"
                >
                  Log out
                </.link>
              <% else %>
                <.link navigate="/users/register" class="hover:text-[#172D52] dark:hover:text-white">
                  Register
                </.link>
                <.link navigate="/users/log-in" class="hover:text-[#172D52] dark:hover:text-white">
                  Log in
                </.link>
              <% end %>
              <.link navigate="/" class="hidden hover:text-[#172D52] dark:hover:text-white sm:inline">
                Back to website
              </.link>
              <.theme_toggle />
            </nav>
          </div>
        </header>
        <main class="mx-auto flex min-h-[calc(100vh-4rem)] max-w-7xl items-center justify-center px-4 py-10 sm:px-6 lg:px-8">
          <div class="w-full max-w-lg">
            <.flash_group flash={@flash} />
            {render_slot(@inner_block)}
          </div>
        </main>
      </div>
    <% end %>
    """
  end

  attr :current_page, :atom, required: true
  attr :student_name, :string, default: "Student"

  def student_side_nav(assigns) do
    ~H"""
    <div class="contents">
      <input id="student-side-nav-toggle" type="checkbox" class="peer hidden" />
      <label
        for="student-side-nav-toggle"
        class="fixed inset-0 z-40 hidden bg-[#101d32]/50 peer-checked:block lg:hidden"
        aria-label="Close student navigation"
      ></label>
      <aside class="fixed inset-y-0 left-0 z-50 flex w-[17rem] -translate-x-full flex-col bg-[#172D52] text-white transition-transform duration-200 peer-checked:translate-x-0 dark:bg-[#0F1D36] lg:static lg:z-auto lg:translate-x-0">
        <div class="flex min-h-20 items-center gap-3 border-b border-white/10 px-5">
          <.link
            navigate="/"
            class="flex size-10 shrink-0 items-center justify-center rounded-xl bg-white/10 text-lg font-black text-[#F2B900]"
          >
            H
          </.link>
          <div class="min-w-0">
            <p class="truncate text-base font-extrabold">HTIMP</p>
            <p class="text-[0.65rem] font-semibold uppercase tracking-[0.16em] text-[#F2B900]">
              Student portal
            </p>
          </div>
          <label
            for="student-side-nav-toggle"
            class="ml-auto cursor-pointer rounded p-1 text-white/70 hover:bg-white/10 lg:hidden"
            aria-label="Close student navigation"
          >
            <.icon name="hero-x-mark" class="size-5" />
          </label>
        </div>

        <div class="border-b border-white/10 px-5 py-4">
          <p class="text-[0.65rem] font-bold uppercase tracking-[0.16em] text-white/45">
            Signed in as
          </p>
          <p class="mt-1 truncate text-sm font-semibold text-white/90">{@student_name}</p>
        </div>

        <nav class="flex-1 space-y-1 overflow-y-auto px-3 py-4" aria-label="Student navigation">
          <.sidebar_link
            href="/student/dashboard"
            icon="hero-squares-2x2"
            label="Dashboard"
            active={@current_page == :dashboard}
          />
          <.sidebar_link
            href="/student/finance"
            icon="hero-banknotes"
            label="Finance"
            active={@current_page == :finance}
          />
          <.sidebar_link
            href="/student/academics"
            icon="hero-academic-cap"
            label="Academics"
            active={@current_page == :academics}
          />
          <.sidebar_link
            href="/student/resources"
            icon="hero-book-open"
            label="Resources"
            active={@current_page == :resources}
          />
          <.sidebar_link
            href="/student/Announcements"
            icon="hero-megaphone"
            label="Announcements"
            active={@current_page == :announcements}
          />
          <.sidebar_link
            href="/users/settings"
            icon="hero-cog-6-tooth"
            label="Settings"
            active={@current_page == :settings}
          />
        </nav>

        <div class="border-t border-white/10 p-4">
          <.link
            navigate="/"
            class="flex items-center gap-3 rounded-lg px-3 py-2.5 text-sm font-semibold text-white/70 transition hover:bg-white/10 hover:text-white"
          >
            <.icon name="hero-arrow-left" class="size-5" /> Back to website
          </.link>
          <p class="mt-3 px-3 text-[0.65rem] text-white/35">© {Date.utc_today().year} HTIMP</p>
        </div>
      </aside>
    </div>
    """
  end

  defp student_page_title(:finance), do: "Finance"
  defp student_page_title(:dashboard), do: "Student dashboard"
  defp student_page_title(:academics), do: "Academics"
  defp student_page_title(:resources), do: "Resources"
  defp student_page_title(:announcements), do: "Announcements"
  defp student_page_title(:settings), do: "Student settings"

  # ---------------------------------------------------------------------------
  # THEME TOGGLE
  # ---------------------------------------------------------------------------

  @doc """
  System / light / dark switch. The script in `root.html.heex` handles the
  `phx:set-theme` event and stores the choice in localStorage.
  """
  def theme_toggle(assigns) do
    ~H"""
    <div
      role="group"
      aria-label="Colour theme"
      class="flex shrink-0 items-center gap-0.5 rounded-full border border-[#172D52]/15 p-0.5 text-[#172D52] dark:border-white/15 dark:text-slate-200"
    >
      <button
        type="button"
        class="flex cursor-pointer rounded-full p-1.5 [[data-theme-source=system]_&]:bg-[#F2B900] [[data-theme-source=system]_&]:text-[#172D52]"
        phx-click={JS.dispatch("phx:set-theme")}
        data-phx-theme="system"
        aria-label="Use system theme"
        title="System theme"
      >
        <.icon name="hero-computer-desktop-micro" class="size-4" />
      </button>
      <button
        type="button"
        class="flex cursor-pointer rounded-full p-1.5 [[data-theme-source=user][data-theme=light]_&]:bg-[#F2B900] [[data-theme-source=user][data-theme=light]_&]:text-[#172D52]"
        phx-click={JS.dispatch("phx:set-theme")}
        data-phx-theme="light"
        aria-label="Use light theme"
        title="Light theme"
      >
        <.icon name="hero-sun-micro" class="size-4" />
      </button>
      <button
        type="button"
        class="flex cursor-pointer rounded-full p-1.5 [[data-theme-source=user][data-theme=dark]_&]:bg-[#F2B900] [[data-theme-source=user][data-theme=dark]_&]:text-[#172D52]"
        phx-click={JS.dispatch("phx:set-theme")}
        data-phx-theme="dark"
        aria-label="Use dark theme"
        title="Dark theme"
      >
        <.icon name="hero-moon-micro" class="size-4" />
      </button>
    </div>
    """
  end

  # ---------------------------------------------------------------------------
  # FLASH MESSAGES
  # ---------------------------------------------------------------------------

  attr :flash, :map, required: true
  attr :id, :string, default: "flash-group"

  def flash_group(assigns) do
    ~H"""
    <div
      id={@id}
      aria-live="polite"
      class="pointer-events-none fixed right-4 top-4 z-[100] flex w-[min(24rem,calc(100vw-2rem))] flex-col gap-2"
    >
      <.flash kind={:info} flash={@flash} />
      <.flash kind={:error} flash={@flash} />
      <.flash
        id="client-error"
        kind={:error}
        title={gettext("Connection interrupted")}
        phx-disconnected={show(".phx-client-error #client-error") |> JS.remove_attribute("hidden")}
        phx-connected={hide("#client-error") |> JS.set_attribute({"hidden", ""})}
        hidden
      >
        {gettext("Attempting to reconnect")}
        <.icon name="hero-arrow-path" class="ml-1 size-3 motion-safe:animate-spin" />
      </.flash>
      <.flash
        id="server-error"
        kind={:error}
        title={gettext("Something went wrong")}
        phx-disconnected={show(".phx-server-error #server-error") |> JS.remove_attribute("hidden")}
        phx-connected={hide("#server-error") |> JS.set_attribute({"hidden", ""})}
        hidden
      >
        {gettext("Attempting to reconnect")}
        <.icon name="hero-arrow-path" class="ml-1 size-3 motion-safe:animate-spin" />
      </.flash>
    </div>
    """
  end

  # ---------------------------------------------------------------------------
  # REUSABLE NAVIGATION COMPONENTS
  # ---------------------------------------------------------------------------

  attr :href, :string, required: true
  attr :label, :string, required: true
  attr :active, :boolean, default: false

  defp nav_link(assigns) do
    ~H"""
    <a
      href={@href}
      class={[
        "whitespace-nowrap text-sm font-semibold transition-colors hover:text-[#8A6A00] dark:hover:text-[#F2B900]",
        (@active && "text-[#8A6A00] dark:text-[#F2B900]") || "text-[#172D52] dark:text-slate-100"
      ]}
      aria-current={@active && "page"}
    >
      {@label}
    </a>
    """
  end

  attr :href, :string, required: true
  attr :label, :string, required: true

  defp mobile_nav_link(assigns) do
    ~H"""
    <a
      href={@href}
      class="rounded-lg px-3 py-2.5 text-sm font-semibold text-[#172D52] dark:text-slate-100 transition hover:bg-[#F1F0EB] dark:hover:bg-white/10"
    >
      {@label}
    </a>
    """
  end

  attr :href, :string, required: true
  attr :icon, :string, required: true
  attr :label, :string, required: true
  attr :active, :boolean, default: false

  defp sidebar_link(assigns) do
    ~H"""
    <a
      href={@href}
      class={[
        "flex items-center gap-3 rounded-lg px-3 py-2.5 text-sm font-medium transition",
        (@active && "bg-[#F2B900] font-bold text-[#172D52] shadow-sm") ||
          "text-white/70 hover:bg-white/10 hover:text-white"
      ]}
      aria-current={@active && "page"}
    >
      <.icon name={@icon} class="size-5 shrink-0" />
      <span class="min-w-0">{@label}</span>
    </a>
    """
  end

  defp signed_in?(%{user: user}), do: not is_nil(user)
  defp signed_in?(_), do: false

  defp user_initials(name) when is_binary(name) do
    name
    |> String.split()
    |> Enum.reject(&(&1 == ""))
    |> Enum.take(2)
    |> Enum.map_join("", &String.first/1)
    |> case do
      "" -> "U"
      initials -> String.upcase(initials)
    end
  end

  defp user_initials(_), do: "U"
end

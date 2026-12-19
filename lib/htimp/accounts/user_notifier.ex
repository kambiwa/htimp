defmodule Htimp.Accounts.UserNotifier do
  import Swoosh.Email

  alias Htimp.Mailer
  alias Htimp.Accounts.User

  # Delivers the email using the application mailer.
  defp deliver(recipient, subject, body) do
    email =
      new()
      |> to(recipient)
      |> from({"Htimp", "contact@example.com"})
      |> subject(subject)
      |> text_body(body)

    with {:ok, _metadata} <- Mailer.deliver(email) do
      {:ok, email}
    end
  end

  @doc """
  Deliver instructions to update a user email.
  """
  def deliver_update_email_instructions(user, url) do
    deliver(user.email, "Update email instructions", """

    ==============================

    Hi #{user.email},

    You can change your email by visiting the URL below:

    #{url}

    If you didn't request this change, please ignore this.

    ==============================
    """)
  end

  @doc """
  Deliver instructions to log in with a magic link.
  """
  def deliver_login_instructions(user, url) do
    case user do
      %User{confirmed_at: nil} -> deliver_confirmation_instructions(user, url)
      _ -> deliver_magic_link_instructions(user, url)
    end
  end

  def deliver_admission_offer(applicant, intake, url) do
    deliver(applicant.email, "HTIMP admission offer", """

    Hello #{applicant.first_name},

    You have been offered admission to #{applicant.programme} for #{intake}.
    Review the offer and accept or decline it using this secure link:

    #{url}

    This link expires in 7 days. If you did not apply, please ignore this email.
    """)
  end

  def deliver_student_registration(email, url) do
    deliver(email, "Complete your HTIMP student registration", """

    Your offer has been accepted. Create your student account and complete
    registration using this secure link:

    #{url}

    This link expires in 7 days.
    """)
  end

  defp deliver_magic_link_instructions(user, url) do
    deliver(user.email, "Log in instructions", """

    ==============================

    Hi #{user.email},

    You can log into your account by visiting the URL below:

    #{url}

    If you didn't request this email, please ignore this.

    ==============================
    """)
  end

  defp deliver_confirmation_instructions(user, url) do
    deliver(user.email, "Confirmation instructions", """

    ==============================

    Hi #{user.email},

    You can confirm your account by visiting the URL below:

    #{url}

    If you didn't create an account with us, please ignore this.

    ==============================
    """)
  end
end

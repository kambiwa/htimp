defmodule Htimp.Repo do
  use Ecto.Repo,
    otp_app: :htimp,
    adapter: Ecto.Adapters.Postgres
end

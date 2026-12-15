defmodule Htimp.Schema.Programme do
  @moduledoc """
  The Programme schema.
  """

  use Ecto.Schema
  import Ecto.Changeset

  schema "programmes" do
    field :institution_id, :integer
    field :department_id, :integer
    field :name, :string
    field :code, :string
    field :level, :string
    field :duration_months, :integer
    field :description, :string
    field :entry_requirements, :string
    field :is_published, :boolean, default: false

    timestamps()
  end

  @doc false
  def changeset(programme, attrs) do
    programme
    |> cast(attrs, [
      :institution_id,
      :department_id,
      :name,
      :code,
      :level,
      :duration_months,
      :description,
      :entry_requirements,
      :is_published
    ])
    |> validate_required([:institution_id, :name, :code])
  end
end

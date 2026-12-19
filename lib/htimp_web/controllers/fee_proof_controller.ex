defmodule HtimpWeb.FeeProofController do
  use HtimpWeb, :controller

  alias Htimp.Finance

  def show(conn, %{"id" => id}) do
    case Finance.get_proof(conn.assigns[:current_scope], id) do
      {:ok, submission, path} ->
        send_download(conn, {:file, path},
          filename: Path.basename(submission.proof_filename),
          disposition: :attachment
        )

      {:error, :unauthorized} ->
        conn |> put_status(:forbidden) |> text("Not allowed")

      {:error, _reason} ->
        conn |> put_status(:not_found) |> text("Proof not found")
    end
  end
end

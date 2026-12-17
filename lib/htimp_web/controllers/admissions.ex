defmodule HtimpWeb.AdmissionFileController do
  use HtimpWeb, :controller

  alias Htimp.Context.Admissions
  alias HtimpWeb.AdmissionsStaff

  @kinds ~w(id_document results supporting)

  # Route this behind your "require authenticated user" pipeline.
  def show(conn, %{"id" => id, "kind" => kind}) when kind in @kinds do
    if AdmissionsStaff.staff?(conn.assigns[:current_scope]) do
      applicant = Admissions.get_applicant!(id)

      with path when is_binary(path) <- Admissions.document_path(applicant, kind),
           true <- File.regular?(path) do
        send_download(conn, {:file, path},
          filename: "#{applicant.reference}-#{kind}#{Path.extname(path)}",
          disposition: :inline
        )
      else
        _ -> conn |> put_status(:not_found) |> text("Document not found")
      end
    else
      conn |> put_status(:forbidden) |> text("Not allowed")
    end
  end

  def show(conn, _params), do: conn |> put_status(:not_found) |> text("Not found")
end

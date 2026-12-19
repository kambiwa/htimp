defmodule Htimp.Students do
  @moduledoc """
  Institution-scoped student records and enrolment filters.
  """

  import Ecto.Query, warn: false

  alias Htimp.Accounts.User
  alias Htimp.Repo

  def dashboard(scope, params \\ %{}) when is_map(params) do
    with {:ok, access} <- access(scope),
         academic_years = list_academic_years(access),
         programmes = list_programmes(access),
         all_courses = list_courses(access),
         {:ok, filters} <- normalize_filters(params, academic_years, programmes, all_courses) do
      courses =
        Enum.filter(all_courses, fn course ->
          is_nil(filters.programme_id) or course.programme_id == filters.programme_id
        end)

      students = list_students(access, filters)

      {:ok,
       %{
         access: access,
         academic_years: academic_years,
         programmes: programmes,
         courses: courses,
         filters: %{
           "academic_year_id" => filter_value(filters.academic_year_id),
           "programme_id" => filter_value(filters.programme_id),
           "course_id" => filter_value(filters.course_id)
         },
         students: students,
         stats: student_stats(students)
       }}
    end
  end

  defp access(%{user: %User{id: id, status: "active"} = user}) when not is_nil(id) do
    roles_query =
      from user_role in "user_roles",
        join: role in "roles",
        on: role.id == user_role.role_id,
        where: user_role.user_id == ^id,
        select: %{institution_id: role.institution_id, permissions: role.permissions}

    roles_query =
      if is_nil(user.institution_id) do
        where(roles_query, [_user_role, role], is_nil(role.institution_id))
      else
        where(
          roles_query,
          [_user_role, role],
          is_nil(role.institution_id) or role.institution_id == ^user.institution_id
        )
      end

    roles = Repo.all(roles_query)

    platform_access? =
      Enum.any?(roles, &(&1.institution_id == nil and "*" in &1.permissions))

    institution_access? =
      Enum.any?(roles, fn role ->
        role.institution_id == user.institution_id and
          Enum.any?(role.permissions, &(&1 in ["students:read", "students:manage", "*"]))
      end)

    cond do
      platform_access? ->
        {:ok, %{level: :platform, institution_id: nil}}

      is_integer(user.institution_id) and institution_access? ->
        {:ok, %{level: :institution, institution_id: user.institution_id}}

      true ->
        {:error, :unauthorized}
    end
  end

  defp access(_scope), do: {:error, :unauthorized}

  defp list_academic_years(access) do
    query =
      from year in "academic_years",
        join: institution in "institutions",
        on: institution.id == year.institution_id,
        order_by: [desc: year.is_current, desc: year.starts_on, asc: institution.name],
        select: %{
          id: year.id,
          name: year.name,
          is_current: year.is_current,
          institution_name: institution.name
        }

    query
    |> scope_to_institution(access, :year)
    |> Repo.all()
  end

  defp list_programmes(access) do
    query =
      from programme in "programmes",
        join: institution in "institutions",
        on: institution.id == programme.institution_id,
        order_by: [asc: programme.name, asc: institution.name],
        select: %{
          id: programme.id,
          name: programme.name,
          code: programme.code,
          institution_name: institution.name
        }

    query
    |> scope_to_institution(access, :programme)
    |> Repo.all()
  end

  defp list_courses(access) do
    query =
      from course in "courses",
        join: programme in "programmes",
        on: programme.id == course.programme_id,
        order_by: [asc: programme.name, asc: course.name],
        select: %{
          id: course.id,
          name: course.name,
          code: course.code,
          year_level: course.year_level,
          programme_id: course.programme_id,
          programme_name: programme.name
        }

    query
    |> scope_to_institution(access, :course)
    |> Repo.all()
  end

  defp scope_to_institution(query, %{level: :platform}, _resource), do: query

  defp scope_to_institution(query, %{level: :institution, institution_id: institution_id}, :year) do
    where(query, [year, _institution], year.institution_id == ^institution_id)
  end

  defp scope_to_institution(
         query,
         %{level: :institution, institution_id: institution_id},
         :programme
       ) do
    where(query, [programme, _institution], programme.institution_id == ^institution_id)
  end

  defp scope_to_institution(
         query,
         %{level: :institution, institution_id: institution_id},
         :course
       ) do
    where(query, [_course, programme], programme.institution_id == ^institution_id)
  end

  defp normalize_filters(params, academic_years, programmes, courses) do
    with {:ok, academic_year_id} <-
           selected_id(Map.get(params, "academic_year_id"), academic_years),
         {:ok, programme_id} <- selected_id(Map.get(params, "programme_id"), programmes),
         {:ok, course_id} <- selected_id(Map.get(params, "course_id"), courses),
         course = Enum.find(courses, &(&1.id == course_id)),
         true <- is_nil(course) or is_nil(programme_id) or course.programme_id == programme_id do
      {:ok,
       %{
         academic_year_id: academic_year_id,
         programme_id: programme_id || (course && course.programme_id),
         course_id: course_id,
         course_year_level: course && course.year_level
       }}
    else
      false -> {:error, :invalid_filter}
      {:error, :invalid_filter} = error -> error
    end
  end

  defp selected_id(nil, _options), do: {:ok, nil}
  defp selected_id("", _options), do: {:ok, nil}

  defp selected_id(value, options) when is_binary(value) do
    case Integer.parse(value) do
      {id, ""} ->
        if Enum.any?(options, &(&1.id == id)), do: {:ok, id}, else: {:error, :invalid_filter}

      _ ->
        {:error, :invalid_filter}
    end
  end

  defp selected_id(_value, _options), do: {:error, :invalid_filter}

  defp list_students(access, filters) do
    enrolments = filtered_enrolments(access, filters)

    course_counts =
      from course in "courses",
        group_by: course.programme_id,
        select: %{programme_id: course.programme_id, course_count: count(course.id)}

    query =
      from student in "students",
        left_join: enrolment in subquery(enrolments),
        on: enrolment.student_id == student.id,
        left_join: user in "users",
        on: user.id == student.user_id,
        left_join: institution in "institutions",
        on: institution.id == student.institution_id,
        left_join: course_count in subquery(course_counts),
        on: course_count.programme_id == enrolment.programme_id,
        order_by: [asc: student.last_name, asc: student.first_name, asc: student.student_no],
        select: %{
          id: student.id,
          student_no: student.student_no,
          first_name: student.first_name,
          last_name: student.last_name,
          email: user.email,
          phone_no: student.phone_no,
          status: student.status,
          institution_name: institution.name,
          academic_year_id: enrolment.academic_year_id,
          academic_year_name: enrolment.academic_year_name,
          programme_id: enrolment.programme_id,
          programme_name: enrolment.programme_name,
          year_level: enrolment.year_level,
          enrolment_status: enrolment.enrolment_status,
          has_enrolment: not is_nil(enrolment.student_id),
          course_count: fragment("COALESCE(?, 0)", course_count.course_count)
        }

    query =
      case access do
        %{level: :platform} ->
          query

        %{level: :institution, institution_id: institution_id} ->
          where(query, [student], student.institution_id == ^institution_id)
      end

    query =
      if filters.academic_year_id || filters.programme_id || filters.course_id do
        where(query, [student, enrolment], not is_nil(enrolment.student_id))
      else
        query
      end

    Repo.all(query)
  end

  defp filtered_enrolments(access, filters) do
    query =
      from enrolment in "enrolments",
        join: student in "students",
        on: student.id == enrolment.student_id,
        join: year in "academic_years",
        on: year.id == enrolment.academic_year_id,
        join: programme in "programmes",
        on: programme.id == enrolment.programme_id,
        order_by: [
          asc: enrolment.student_id,
          desc: year.is_current,
          desc: year.starts_on,
          desc: enrolment.id
        ],
        distinct: [asc: enrolment.student_id],
        select: %{
          student_id: enrolment.student_id,
          academic_year_id: year.id,
          academic_year_name: year.name,
          programme_id: programme.id,
          programme_name: programme.name,
          year_level: enrolment.year_level,
          enrolment_status: enrolment.status
        }

    query =
      case access do
        %{level: :platform} ->
          query

        %{level: :institution, institution_id: institution_id} ->
          where(query, [enrolment, student], student.institution_id == ^institution_id)
      end

    query =
      if filters.academic_year_id do
        where(
          query,
          [enrolment, _student, year, _programme],
          year.id == ^filters.academic_year_id
        )
      else
        query
      end

    query =
      if filters.programme_id do
        where(
          query,
          [enrolment, _student, _year, programme],
          programme.id == ^filters.programme_id
        )
      else
        query
      end

    if filters.course_year_level do
      where(query, [enrolment], enrolment.year_level == ^filters.course_year_level)
    else
      query
    end
  end

  defp student_stats(students) do
    %{
      total: length(students),
      active: Enum.count(students, &(&1.status == "active")),
      enrolled: Enum.count(students, & &1.has_enrolment),
      programmes:
        students
        |> Enum.map(& &1.programme_id)
        |> Enum.reject(&is_nil/1)
        |> Enum.uniq()
        |> length()
    }
  end

  defp filter_value(nil), do: ""
  defp filter_value(value), do: to_string(value)
end

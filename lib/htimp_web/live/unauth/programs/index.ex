defmodule HtimpWeb.Unauth.Programs.Index do
  use HtimpWeb, :live_view

  # PROGRAMMES: verified. Source: Nursing and Midwifery Council of Zambia (GNC)
  # register of approved training institutions, entry 50,
  # "Lewanika College of Nursing and Midwifery", Lewanika General Hospital, Mongu.
  #
  # COURSES: NOT verified against Lewanika's own curriculum. They are indicative
  # subject areas typical of Zambian nursing and midwifery diplomas. Replace each
  # `years` list with the college's official course list before publishing.
  @programmes [
    %{
      id: "nursing",
      name: "Diploma in Nursing",
      duration: "3 years",
      icon: "hero-heart",
      text:
        "Build the knowledge, clinical skill and compassion at the centre of nursing practice.",
      years: [
        %{
          label: "Year 1",
          courses: [
            "Anatomy and Physiology",
            "Fundamentals of Nursing",
            "Microbiology and Parasitology",
            "Psychology and Sociology",
            "Nutrition",
            "Communication and Health Education"
          ]
        },
        %{
          label: "Year 2",
          courses: [
            "Medical Nursing",
            "Surgical Nursing",
            "Pharmacology and Therapeutics",
            "Paediatric Nursing",
            "Mental Health Nursing",
            "Community Health Nursing"
          ]
        },
        %{
          label: "Year 3",
          courses: [
            "Maternal and Newborn Health",
            "Emergency and Critical Care",
            "Leadership and Management in Nursing",
            "Research Methods",
            "Professional Ethics and Law",
            "Consolidated Clinical Practice"
          ]
        }
      ]
    },
    %{
      id: "midwifery",
      name: "Diploma in Midwifery",
      duration: "3 years",
      icon: "hero-sparkles",
      text: "Prepare to care for mothers and newborns through pregnancy, birth and beyond.",
      years: [
        %{
          label: "Year 1",
          courses: [
            "Anatomy and Physiology",
            "Fundamentals of Midwifery",
            "Reproductive Health",
            "Normal Pregnancy and Antenatal Care",
            "Microbiology and Parasitology",
            "Communication and Counselling"
          ]
        },
        %{
          label: "Year 2",
          courses: [
            "Normal Labour and Birth",
            "Postnatal and Newborn Care",
            "Pharmacology",
            "Obstetric Complications",
            "Neonatal Care",
            "Family Planning"
          ]
        },
        %{
          label: "Year 3",
          courses: [
            "Emergency Obstetric and Newborn Care",
            "Management of High-Risk Pregnancy",
            "Leadership and Management",
            "Research Methods",
            "Professional Ethics and Law",
            "Consolidated Clinical Practice"
          ]
        }
      ]
    },
    %{
      id: "phn",
      name: "Diploma in Public Health Nursing",
      duration: "3 years",
      icon: "hero-globe-alt",
      text: "Take nursing into communities, with a focus on prevention and health promotion.",
      years: [
        %{
          label: "Year 1",
          courses: [
            "Anatomy and Physiology",
            "Fundamentals of Nursing",
            "Introduction to Public Health",
            "Sociology and Anthropology",
            "Nutrition",
            "Communication and Health Education"
          ]
        },
        %{
          label: "Year 2",
          courses: [
            "Epidemiology and Biostatistics",
            "Community Health Nursing",
            "Environmental Health",
            "Communicable Disease Control",
            "Maternal and Child Health",
            "Health Promotion"
          ]
        },
        %{
          label: "Year 3",
          courses: [
            "Primary Health Care Management",
            "Non-communicable Diseases",
            "Health Programme Planning and Evaluation",
            "Research Methods",
            "Professional Ethics and Law",
            "Community Placement"
          ]
        }
      ]
    },
    %{
      id: "abridged",
      name: "Certificate to Diploma in Nursing",
      duration: "1 year · Abridged",
      icon: "hero-arrow-trending-up",
      text: "An upgrading route for certificate nurses ready to take the next step.",
      years: [
        %{
          label: "Abridged year",
          courses: [
            "Advanced Medical and Surgical Nursing",
            "Pharmacology and Therapeutics",
            "Community Health Nursing",
            "Leadership and Management in Nursing",
            "Research Methods",
            "Professional Ethics and Law",
            "Consolidated Clinical Practice"
          ]
        }
      ]
    }
  ]

  @impl true
  def mount(_params, _session, socket) do
    {:ok,
     socket
     |> assign_new(:current_scope, fn -> nil end)
     |> assign(
       page_title: "Programmes",
       programmes: @programmes,
       selected: hd(@programmes)
     )}
  end

  @impl true
  def handle_event("select", %{"id" => id}, socket) do
    case Enum.find(@programmes, &(&1.id == id)) do
      nil -> {:noreply, socket}
      programme -> {:noreply, assign(socket, selected: programme)}
    end
  end
end

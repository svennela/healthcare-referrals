class PatientSerializer
  def initialize(patient)
    @patient = patient
  end

  def as_json(*)
    {
      id: @patient.id,
      first_name: @patient.first_name,
      last_name: @patient.last_name,
      date_of_birth: @patient.date_of_birth&.iso8601,
      external_id: @patient.external_id,
      created_at: @patient.created_at&.iso8601,
      updated_at: @patient.updated_at&.iso8601
    }
  end
end

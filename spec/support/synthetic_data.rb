module SyntheticData
  def create_patient(overrides = {})
    Patient.create!(
      {
        first_name: "Avery",
        last_name: "Sample",
        date_of_birth: Date.new(1984, 3, 15),
        external_id: "SYN-#{SecureRandom.hex(6)}"
      }.merge(overrides)
    )
  end

  def create_referral(patient: nil, **overrides)
    Referral.create!(
      {
        patient: patient || create_patient,
        specialty: "cardiology",
        status: "pending",
        notes: "Synthetic referral for a demonstration record."
      }.merge(overrides)
    )
  end
end

# Synthetic demonstration records only. These names and identifiers are fictional.
# This file refuses to run in production so demonstration rows are not loaded there.

if Rails.env.production?
  abort("Refusing to load synthetic seed data in production.")
end

patients = [
  {
    first_name: "Avery",
    last_name: "Sample",
    date_of_birth: Date.new(1984, 3, 15),
    external_id: "SYN-PAT-001"
  },
  {
    first_name: "Blair",
    last_name: "Example",
    date_of_birth: Date.new(1992, 11, 2),
    external_id: "SYN-PAT-002"
  },
  {
    first_name: "Casey",
    last_name: "Demo",
    date_of_birth: Date.new(1976, 7, 28),
    external_id: "SYN-PAT-003"
  }
].map do |attributes|
  Patient.find_or_create_by!(external_id: attributes[:external_id]) do |patient|
    patient.assign_attributes(attributes)
  end
end

[
  {
    patient: patients[0],
    specialty: "cardiology",
    status: "pending",
    notes: "Synthetic seed: new cardiology referral. Not a real patient."
  },
  {
    patient: patients[1],
    specialty: "dermatology",
    status: "completed",
    notes: "Synthetic seed: completed dermatology referral. Not a real patient."
  },
  {
    patient: patients[2],
    specialty: "neurology",
    status: "failed",
    notes: "Synthetic seed: failed neurology referral. Not a real patient."
  }
].each do |attributes|
  Referral.find_or_create_by!(
    patient: attributes[:patient],
    specialty: attributes[:specialty],
    notes: attributes[:notes]
  ) do |referral|
    referral.status = attributes[:status]
  end
end

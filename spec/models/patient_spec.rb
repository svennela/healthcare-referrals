require "rails_helper"

RSpec.describe Patient do
  describe "associations" do
    it "has many referrals and refuses to delete a patient who has one" do
      patient = create_patient
      referral = create_referral(patient: patient)

      expect(patient.referrals).to contain_exactly(referral)
      expect { patient.destroy }.to raise_error(ActiveRecord::DeleteRestrictionError)
      expect(patient.reload).to be_persisted
      expect(referral.reload).to be_persisted
    end
  end

  describe "validations" do
    it "accepts a synthetic patient and normalizes the external id" do
      patient = create_patient(external_id: " syn-pat-100 ")

      expect(patient).to be_valid
      expect(patient.external_id).to eq("SYN-PAT-100")
    end

    it "requires a name and a plausible date of birth" do
      patient = Patient.new(first_name: "", last_name: "Sample", date_of_birth: Date.current + 1, external_id: "SYN-1")

      expect(patient).not_to be_valid
      expect(patient.errors[:first_name]).to be_present
      expect(patient.errors[:date_of_birth]).to include("cannot be in the future")
    end

    it "rejects a date of birth before 1900 and accepts today" do
      too_old = Patient.new(first_name: "Avery", last_name: "Sample", date_of_birth: Date.new(1899, 12, 31), external_id: "SYN-OLD")
      born_today = build_valid_patient(date_of_birth: Date.current)

      expect(too_old).not_to be_valid
      expect(too_old.errors[:date_of_birth]).to include("must be on or after 1900-01-01")
      expect(born_today).to be_valid
    end

    it "rejects a duplicated external id regardless of case" do
      create_patient(external_id: "SYN-PAT-001")
      duplicate = Patient.new(first_name: "Blair", last_name: "Example", date_of_birth: Date.new(1992, 11, 2), external_id: "syn-pat-001")

      expect(duplicate).not_to be_valid
      expect(duplicate.errors[:external_id]).to include("has already been taken")
    end

    it "rejects an external id with spaces or punctuation outside the allowed set" do
      patient = build_valid_patient(external_id: "SYN PAT")

      expect(patient).not_to be_valid
      expect(patient.errors[:external_id]).to be_present
    end
  end

  def build_valid_patient(overrides = {})
    Patient.new(
      {
        first_name: "Casey",
        last_name: "Demo",
        date_of_birth: Date.new(1976, 7, 28),
        external_id: "SYN-NEW-1"
      }.merge(overrides)
    )
  end
end

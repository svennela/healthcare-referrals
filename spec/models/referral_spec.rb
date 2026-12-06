require "rails_helper"

RSpec.describe Referral do
  describe "associations" do
    it "belongs to a patient" do
      patient = create_patient
      referral = create_referral(patient: patient)

      expect(referral.patient).to eq(patient)
    end

    it "requires a patient" do
      referral = Referral.new(specialty: "cardiology", status: "pending")

      expect(referral).not_to be_valid
      expect(referral.errors[:patient]).to be_present
    end
  end

  describe "validations" do
    it "defaults to pending and stores a known specialty in lowercase" do
      referral = Referral.create!(
        patient: create_patient,
        specialty: " Cardiology ",
        notes: "  Synthetic note  "
      )

      expect(referral.status).to eq("pending")
      expect(referral).to be_pending
      expect(referral.specialty).to eq("cardiology")
      expect(referral.notes).to eq("Synthetic note")
    end

    it "rejects an unknown specialty and notes that are too long" do
      patient = create_patient
      referral = Referral.new(patient: patient, specialty: "alchemy", notes: "x" * 2_001)

      expect(referral).not_to be_valid
      expect(referral.errors[:specialty]).to include("is not included in the list")
      expect(referral.errors[:notes]).to be_present
    end

    it "turns blank notes into nil" do
      referral = create_referral(notes: "   ")

      expect(referral.notes).to be_nil
    end

    it "rejects an unknown status in the model and in the database" do
      referral = create_referral
      referral.status = "done"

      expect(referral).not_to be_valid
      expect(referral.errors[:status]).to include("is not included in the list")
      expect {
        referral.update_column(:status, "done")
      }.to raise_error(ActiveRecord::StatementInvalid)
    end
  end
end

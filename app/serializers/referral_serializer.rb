class ReferralSerializer
  def initialize(referral)
    @referral = referral
  end

  def as_json(*)
    {
      id: @referral.id,
      patient_id: @referral.patient_id,
      specialty: @referral.specialty,
      status: @referral.status.to_s,
      notes: @referral.notes,
      created_at: @referral.created_at&.iso8601,
      updated_at: @referral.updated_at&.iso8601
    }
  end
end

module Referrals
  class CreateReferral
    Result = Data.define(:referral, :enqueued)

    def self.call(patient:, specialty:, notes:)
      referral = Referral.new(patient: patient, specialty: specialty, notes: notes, status: :pending)
      referral.save!
      Result.new(referral: referral, enqueued: enqueue(referral))
    end

    def self.enqueue(referral)
      ProcessReferralJob.perform_async(referral.id)
      true
    rescue RedisClient::Error => error
      # Do not log the exception message. Redis client errors can include the URL.
      Rails.logger.error("ProcessReferralJob enqueue failed referral_id=#{referral.id} error=#{error.class}")
      false
    end
    private_class_method :enqueue
  end
end

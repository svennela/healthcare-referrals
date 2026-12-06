module Referrals
  # Queues every referral that has not reached a terminal state.
  # Safe to run repeatedly: ProcessReferral ignores completed and failed rows,
  # and a second job for a pending or processing row finishes the same update.
  class EnqueueOpenReferrals
    def self.call
      enqueued = 0

      Referral.where(status: [ :pending, :processing ]).find_each do |referral|
        ProcessReferralJob.perform_async(referral.id)
        enqueued += 1
      end

      enqueued
    end
  end
end

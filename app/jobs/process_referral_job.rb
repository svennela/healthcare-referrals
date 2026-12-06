class ProcessReferralJob
  include Sidekiq::Job

  # Five retries after the first attempt. Exhausted jobs are marked failed
  # unless a concurrent attempt already completed the referral.
  sidekiq_options queue: "referrals", retry: 5, dead: true

  def perform(referral_id)
    Referrals::ProcessReferral.call(normalize_id(referral_id))
  end

  sidekiq_retries_exhausted do |job, exception|
    referral_id = Integer(job["args"]&.first)
    Referrals::ProcessReferral.mark_failed(referral_id)
    Rails.logger.error(
      "ProcessReferralJob exhausted retries referral_id=#{referral_id} error=#{exception.class}"
    )
  rescue ArgumentError, TypeError
    Rails.logger.error(
      "ProcessReferralJob exhausted retries with an invalid id error=#{exception.class}"
    )
  end

  private

  def normalize_id(referral_id)
    Integer(referral_id)
  rescue ArgumentError, TypeError
    Rails.logger.error("ProcessReferralJob ignored an invalid referral id")
    nil
  end
end

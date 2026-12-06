module Referrals
  # Moves a referral to completed exactly once.
  #
  # The row lock makes concurrent workers and Sidekiq retries safe:
  # a completed referral is left alone, a failed referral is left alone,
  # and a second attempt that finds "processing" finishes the same transition.
  # The work itself has no external side effect, so repeating it does not
  # double-apply anything.
  class ProcessReferral
    class Error < StandardError; end

    def self.call(referral_id)
      return if referral_id.nil?

      new(referral_id).call
    end

    def self.mark_failed(referral_id)
      return if referral_id.nil?

      referral = Referral.find_by(id: referral_id)
      return if referral.nil?

      referral.with_lock do
        return if referral.completed? || referral.failed?

        referral.update!(status: :failed)
      end
    rescue ActiveRecord::RecordNotFound
      nil
    end

    def initialize(referral_id)
      @referral_id = referral_id
    end

    def call
      referral = Referral.find_by(id: @referral_id)
      return if referral.nil?

      claim(referral)
      referral.reload
      return if referral.completed? || referral.failed? || !referral.processing?

      ensure_processable!(referral)
      complete(referral)
    rescue ActiveRecord::RecordNotFound
      nil
    end

    private

    def claim(referral)
      referral.with_lock do
        return if referral.completed? || referral.failed?

        referral.update!(status: :processing) if referral.pending?
      end
    rescue ActiveRecord::RecordNotFound
      nil
    end

    def ensure_processable!(referral)
      raise Error, "Referral #{referral.id} cannot be processed without a specialty" if referral.specialty.blank?
    end

    def complete(referral)
      referral.with_lock do
        return if referral.completed? || referral.failed?
        return unless referral.processing?

        referral.update!(status: :completed)
      end
      Rails.logger.info("Processed referral id=#{referral.id} status=completed")
    rescue ActiveRecord::RecordNotFound
      nil
    end
  end
end

require "rails_helper"

RSpec.describe ProcessReferralJob do
  it "completes a pending referral and does nothing on a second run" do
    referral = create_referral(status: :pending)

    described_class.new.perform(referral.id)
    expect(referral.reload).to be_completed

    updated_at = referral.updated_at
    described_class.new.perform(referral.id)

    expect(referral.reload).to be_completed
    expect(referral.updated_at).to eq(updated_at)
  end

  it "finishes a referral that was left in processing" do
    referral = create_referral(status: :processing)

    described_class.new.perform(referral.id)

    expect(referral.reload).to be_completed
  end

  it "keeps the claimed referral in processing when work fails, then completes on retry" do
    referral = create_referral(status: :pending)
    attempts = 0

    allow_any_instance_of(Referrals::ProcessReferral).to receive(:ensure_processable!).and_wrap_original do |method, *args|
      attempts += 1
      raise Referrals::ProcessReferral::Error, "temporary failure" if attempts == 1

      method.call(*args)
    end

    expect { described_class.new.perform(referral.id) }.to raise_error(Referrals::ProcessReferral::Error)
    expect(referral.reload).to be_processing

    described_class.new.perform(referral.id)
    expect(referral.reload).to be_completed

    described_class.new.perform(referral.id)
    expect(referral.reload).to be_completed
  end

  it "ignores a missing referral and an id that is not an integer" do
    expect { described_class.new.perform(-1) }.not_to raise_error
    expect { described_class.new.perform("not-an-id") }.not_to raise_error
  end

  it "does not move a completed referral back to processing or failed" do
    referral = create_referral(status: :completed)

    described_class.new.perform(referral.id)
    exhaust_retries(referral.id)

    expect(referral.reload).to be_completed
  end

  it "marks the referral failed when retries are exhausted, and only once" do
    referral = create_referral(status: :processing)

    exhaust_retries(referral.id)
    expect(referral.reload).to be_failed

    exhaust_retries(referral.id)
    expect(referral.reload).to be_failed
  end

  it "enqueues pending and processing referrals without enqueueing terminal ones" do
    pending = create_referral(status: :pending)
    processing = create_referral(status: :processing)
    create_referral(status: :completed)
    create_referral(status: :failed)
    described_class.clear

    count = Referrals::EnqueueOpenReferrals.call

    expect(count).to eq(2)
    enqueued_ids = described_class.jobs.map { |job| job["args"].first }
    expect(enqueued_ids).to contain_exactly(pending.id, processing.id)
  end

  def exhaust_retries(referral_id)
    block = described_class.sidekiq_retries_exhausted_block
    raise "missing sidekiq_retries_exhausted callback" if block.nil?

    block.call({ "class" => described_class.name, "args" => [ referral_id ] }, RuntimeError.new("worker gave up"))
  end
end

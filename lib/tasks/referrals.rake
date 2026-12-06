namespace :referrals do
  desc "Enqueue processing for pending and processing referrals. Safe to run more than once."
  task enqueue_open: :environment do
    count = Referrals::EnqueueOpenReferrals.call
    puts "Enqueued #{count} open referral(s)."
  end
end

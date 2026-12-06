require "rails_helper"

RSpec.describe "Referrals API" do
  describe "GET /api/referrals" do
    it "returns referrals newest first" do
      older = create_referral(specialty: "dermatology", created_at: 2.days.ago)
      newer = create_referral(specialty: "neurology", created_at: 1.hour.ago)

      get "/api/referrals"

      expect(response).to have_http_status(:ok)
      expect(json_body["referrals"].map { |referral| referral["id"] }).to eq([ newer.id, older.id ])
      expect(json_body["referrals"].first).to include(
        "patient_id" => newer.patient_id,
        "specialty" => "neurology",
        "status" => "pending"
      )
    end
  end

  describe "GET /api/referrals/:id" do
    it "returns one referral" do
      referral = create_referral(notes: "Synthetic referral for a demonstration record.")

      get "/api/referrals/#{referral.id}"

      expect(response).to have_http_status(:ok)
      expect(json_body["referral"]).to include(
        "id" => referral.id,
        "patient_id" => referral.patient_id,
        "specialty" => "cardiology",
        "status" => "pending",
        "notes" => "Synthetic referral for a demonstration record."
      )
    end

    it "returns 404 when the referral does not exist" do
      get "/api/referrals/999999999"

      expect(response).to have_http_status(:not_found)
      expect(json_body.dig("error", "code")).to eq("not_found")
      expect(json_body.dig("error", "message")).to eq("Resource not found")
    end
  end

  describe "POST /api/referrals" do
    it "creates a pending referral, ignores a client status, and enqueues processing" do
      patient = create_patient

      expect {
        post "/api/referrals", params: {
          referral: {
            patient_id: patient.id,
            specialty: "Oncology",
            status: "completed",
            notes: "Synthetic oncology referral."
          }
        }, as: :json
      }.to change(ProcessReferralJob.jobs, :size).by(1)

      expect(response).to have_http_status(:created)
      expect(json_body["referral"]).to include(
        "patient_id" => patient.id,
        "specialty" => "oncology",
        "status" => "pending",
        "notes" => "Synthetic oncology referral."
      )
      expect(json_body.dig("meta", "job_enqueued")).to be(true)
      expect(ProcessReferralJob.jobs.last["args"]).to eq([ json_body.dig("referral", "id") ])
    end

    it "processes the referral when Sidekiq runs the job inline" do
      patient = create_patient

      Sidekiq::Testing.inline! do
        post "/api/referrals", params: {
          referral: { patient_id: patient.id, specialty: "radiology", notes: "Synthetic inline referral." }
        }, as: :json
      end

      referral = Referral.find(json_body.dig("referral", "id"))
      expect(response).to have_http_status(:created)
      expect(json_body.dig("referral", "status")).to eq("pending")
      expect(referral).to be_completed
    end

    it "returns 404 when the patient does not exist" do
      post "/api/referrals", params: {
        referral: { patient_id: 999_999_999, specialty: "cardiology" }
      }, as: :json

      expect(response).to have_http_status(:not_found)
      expect(Referral.count).to eq(0)
    end

    it "returns 422 for an unknown specialty" do
      patient = create_patient

      post "/api/referrals", params: {
        referral: { patient_id: patient.id, specialty: "alchemy" }
      }, as: :json

      expect(response).to have_http_status(:unprocessable_content)
      expect(json_body.dig("error", "details")).to include(hash_including("field" => "specialty"))
      expect(ProcessReferralJob.jobs).to be_empty
    end

    it "returns 400 when the referral key is missing" do
      post "/api/referrals", params: {}, as: :json

      expect(response).to have_http_status(:bad_request)
      expect(json_body.dig("error", "code")).to eq("bad_request")
    end

    it "returns 503 and keeps the referral pending when Redis cannot accept the job" do
      patient = create_patient
      allow(ProcessReferralJob).to receive(:perform_async).and_raise(RedisClient::CannotConnectError.new("down"))

      post "/api/referrals", params: {
        referral: { patient_id: patient.id, specialty: "psychiatry", notes: "Synthetic queued-later referral." }
      }, as: :json

      expect(response).to have_http_status(:service_unavailable)
      expect(json_body.dig("meta", "job_enqueued")).to be(false)
      expect(json_body.dig("error", "code")).to eq("service_unavailable")
      referral = Referral.find(json_body.dig("referral", "id"))
      expect(referral).to be_pending
      expect(referral.specialty).to eq("psychiatry")
    end
  end
end

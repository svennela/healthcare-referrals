require "rails_helper"

RSpec.describe "Patients API" do
  describe "GET /api/patients" do
    it "returns an empty list" do
      get "/api/patients"

      expect(response).to have_http_status(:ok)
      expect(json_body).to eq("patients" => [])
    end

    it "returns synthetic patients newest first" do
      older = create_patient(external_id: "SYN-OLDER", created_at: 2.days.ago)
      newer = create_patient(external_id: "SYN-NEWER", created_at: 1.hour.ago)

      get "/api/patients"

      expect(response).to have_http_status(:ok)
      expect(json_body["patients"].map { |patient| patient["id"] }).to eq([ newer.id, older.id ])
      expect(json_body["patients"].first).to include(
        "first_name" => "Avery",
        "last_name" => "Sample",
        "date_of_birth" => "1984-03-15",
        "external_id" => "SYN-NEWER"
      )
    end
  end

  describe "POST /api/patients" do
    it "creates a patient" do
      post "/api/patients", params: {
        patient: {
          first_name: "Drew",
          last_name: "Synthetic",
          date_of_birth: "1990-01-20",
          external_id: "syn-pat-200"
        }
      }, as: :json

      expect(response).to have_http_status(:created)
      expect(json_body["patient"]).to include(
        "first_name" => "Drew",
        "last_name" => "Synthetic",
        "date_of_birth" => "1990-01-20",
        "external_id" => "SYN-PAT-200"
      )
      expect(Patient.find_by(external_id: "SYN-PAT-200")).to be_present
    end

    it "returns 422 when the payload is invalid" do
      post "/api/patients", params: {
        patient: { first_name: "", last_name: "Synthetic", date_of_birth: "1990-01-20", external_id: "SYN-PAT-201" }
      }, as: :json

      expect(response).to have_http_status(:unprocessable_content)
      expect(json_body.dig("error", "code")).to eq("unprocessable_entity")
      expect(json_body.dig("error", "details")).to include(
        hash_including("field" => "first_name")
      )
    end

    it "returns 422 for a duplicate external id" do
      create_patient(external_id: "SYN-PAT-202")

      post "/api/patients", params: {
        patient: {
          first_name: "Eden",
          last_name: "Placeholder",
          date_of_birth: "1988-05-05",
          external_id: "syn-pat-202"
        }
      }, as: :json

      expect(response).to have_http_status(:unprocessable_content)
      expect(json_body.dig("error", "details")).to include(
        hash_including("field" => "external_id", "message" => "has already been taken")
      )
    end

    it "returns 400 when the patient value is empty" do
      post "/api/patients", params: { patient: nil }, as: :json

      expect(response).to have_http_status(:bad_request)
      expect(json_body.dig("error", "code")).to eq("bad_request")
    end

    it "returns 400 for malformed JSON" do
      post "/api/patients", params: "{", headers: {
        "CONTENT_TYPE" => "application/json",
        "ACCEPT" => "application/json"
      }

      expect(response).to have_http_status(:bad_request)
      expect(json_body.dig("error", "code")).to eq("bad_request")
    end
  end

  describe "unknown routes" do
    it "returns JSON" do
      get "/api/does-not-exist"

      expect(response).to have_http_status(:not_found)
      expect(response.media_type).to eq("application/json")
      expect(json_body.dig("error", "code")).to eq("not_found")
    end
  end
end

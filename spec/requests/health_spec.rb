require "rails_helper"

RSpec.describe "Health" do
  describe "GET /health" do
    it "reports database and redis readiness" do
      get "/health"

      expect(response).to have_http_status(:ok)
      expect(response.media_type).to eq("application/json")
      expect(json_body).to eq(
        "status" => "ok",
        "checks" => { "database" => "ok", "redis" => "ok" }
      )
    end

    it "returns 503 when redis cannot be reached" do
      allow(RedisClient).to receive(:new).and_raise(StandardError, "connection refused")

      get "/health"

      expect(response).to have_http_status(:service_unavailable)
      expect(json_body["status"]).to eq("degraded")
      expect(json_body.dig("checks", "database")).to eq("ok")
      expect(json_body.dig("checks", "redis")).to eq("unavailable")
    end
  end

  describe "GET /up" do
    it "responds when the process is alive" do
      get "/up"

      expect(response).to have_http_status(:ok)
    end
  end
end

require "rails_helper"

RSpec.describe "Health" do
  # A fake host and password, so the specs can prove neither reaches the response.
  def secret_detail
    "could not connect to db.internal:5432 password=hunter2"
  end

  def simulate_database_outage
    allow(ActiveRecord::Base).to receive(:with_connection)
      .and_raise(ActiveRecord::ConnectionNotEstablished, secret_detail)
  end

  def simulate_redis_outage
    allow(RedisClient).to receive(:new)
      .and_raise(RedisClient::CannotConnectError, secret_detail)
  end

  def expect_no_internal_details
    expect(response.body).not_to include("db.internal", "hunter2", "ConnectionNotEstablished", "CannotConnectError")
  end

  describe "GET /health" do
    it "reports that the process is alive" do
      get "/health"

      expect(response).to have_http_status(:ok)
      expect(response.media_type).to eq("application/json")
      expect(json_body).to eq("status" => "ok")
    end

    it "stays ok when PostgreSQL and Redis are both unavailable" do
      simulate_database_outage
      simulate_redis_outage

      get "/health"

      expect(response).to have_http_status(:ok)
      expect(json_body).to eq("status" => "ok")
    end
  end

  describe "GET /ready" do
    it "returns 200 when PostgreSQL accepts queries" do
      get "/ready"

      expect(response).to have_http_status(:ok)
      expect(response.media_type).to eq("application/json")
      expect(json_body).to eq(
        "status" => "ok",
        "checks" => { "database" => "ok" }
      )
    end

    it "returns 503 without internal details when PostgreSQL cannot be reached" do
      simulate_database_outage

      get "/ready"

      expect(response).to have_http_status(:service_unavailable)
      expect(json_body).to eq(
        "status" => "unavailable",
        "checks" => { "database" => "unavailable" }
      )
      expect_no_internal_details
    end

    it "stays ready when Redis is unavailable" do
      simulate_redis_outage

      get "/ready"

      expect(response).to have_http_status(:ok)
    end
  end

  describe "GET /health/redis" do
    it "returns 200 when Redis answers PING" do
      get "/health/redis"

      expect(response).to have_http_status(:ok)
      expect(json_body).to eq(
        "status" => "ok",
        "checks" => { "redis" => "ok" }
      )
    end

    it "returns 503 without internal details when Redis cannot be reached" do
      simulate_redis_outage

      get "/health/redis"

      expect(response).to have_http_status(:service_unavailable)
      expect(json_body).to eq(
        "status" => "unavailable",
        "checks" => { "redis" => "unavailable" }
      )
      expect_no_internal_details
    end
  end

  describe "GET /up" do
    it "responds when the process is alive" do
      get "/up"

      expect(response).to have_http_status(:ok)
    end
  end
end

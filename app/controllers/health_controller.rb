class HealthController < ApplicationController
  def show
    checks = {
      database: database_status,
      redis: redis_status
    }
    healthy = checks.values.all? { |value| value == "ok" }

    render json: {
      status: healthy ? "ok" : "degraded",
      checks: checks
    }, status: healthy ? :ok : :service_unavailable
  end

  private

  def database_status
    ActiveRecord::Base.with_connection do |connection|
      connection.select_value("SELECT 1")
    end
    "ok"
  rescue StandardError => error
    Rails.logger.error("health database check failed error=#{error.class}")
    "unavailable"
  end

  def redis_status
    client = nil
    client = RedisClient.new(
      url: HealthcareReferrals::RedisConfig.url,
      timeout: 1,
      reconnect_attempts: 0
    )
    client.call("PING")
    "ok"
  rescue StandardError => error
    Rails.logger.error("health redis check failed error=#{error.class}")
    "unavailable"
  ensure
    close_quietly(client)
  end

  def close_quietly(client)
    client&.close
  rescue StandardError
    nil
  end
end

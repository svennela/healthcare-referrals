class HealthController < ApplicationController
  # Liveness: the process can serve a request. Touches no dependency.
  def show
    render json: { status: "ok" }
  end

  # Readiness: PostgreSQL accepts queries. The connection attempt is bounded by
  # connect_timeout in config/database.yml.
  def ready
    render_check(:database, database_status)
  end

  # Redis monitoring, kept out of readiness on purpose. A Redis outage only
  # stops new referral jobs from being queued (POST /api/referrals still saves
  # the row and answers 503), so it must not take every instance out of the
  # load balancer.
  def redis
    render_check(:redis, redis_status)
  end

  private

  # Responses carry only "ok" or "unavailable". Logs carry only the error class.
  def render_check(name, result)
    ok = result == "ok"

    render json: {
      status: ok ? "ok" : "unavailable",
      checks: { name => result }
    }, status: ok ? :ok : :service_unavailable
  end

  def database_status
    ActiveRecord::Base.with_connection do |connection|
      connection.select_value("SELECT 1")
    end
    "ok"
  rescue StandardError => error
    Rails.logger.error("readiness database check failed error=#{error.class}")
    "unavailable"
  end

  def redis_status
    client = RedisClient.new(
      url: HealthcareReferrals::RedisConfig.url,
      timeout: 1,
      reconnect_attempts: 0
    )
    client.call("PING")
    "ok"
  rescue StandardError => error
    # Do not log the message. Redis client errors can include the URL.
    Rails.logger.error("redis check failed error=#{error.class}")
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

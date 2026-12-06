require "redis-client"
require "sidekiq"

module HealthcareReferrals
  module RedisConfig
    module_function

    DEFAULT_URL = "redis://127.0.0.1:6379"

    def url
      if Rails.env.production?
        ENV.fetch("REDIS_URL")
      else
        database = Rails.env.test? ? 1 : 0
        ENV.fetch("REDIS_URL") { "#{DEFAULT_URL}/#{database}" }
      end
    end
  end
end

redis_options = { url: HealthcareReferrals::RedisConfig.url }

Sidekiq.configure_server do |config|
  config.redis = redis_options
end

Sidekiq.configure_client do |config|
  config.redis = redis_options
end

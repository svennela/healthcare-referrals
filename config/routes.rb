Rails.application.routes.draw do
  # /health and /up: liveness. /ready: PostgreSQL readiness.
  # /health/redis: Redis monitoring only, never a readiness gate.
  get "health", to: "health#show"
  get "health/redis", to: "health#redis"
  get "ready", to: "health#ready"
  get "up" => "rails/health#show", as: :rails_health_check

  namespace :api do
    resources :patients, only: [ :index, :create ]
    resources :referrals, only: [ :index, :show, :create ]
  end
end

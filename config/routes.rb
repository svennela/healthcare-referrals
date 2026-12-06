Rails.application.routes.draw do
  # Dependency readiness. /up remains the process liveness probe from Rails.
  get "health", to: "health#show"
  get "up" => "rails/health#show", as: :rails_health_check

  namespace :api do
    resources :patients, only: [ :index, :create ]
    resources :referrals, only: [ :index, :show, :create ]
  end
end

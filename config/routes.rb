require 'sidekiq/web'

Rails::HealthController.skip_before_action :_ensure_session_id, raise: false
Rails::HealthController.skip_before_action :_assign_channel_token, raise: false

Rails.application.routes.draw do
  get 'up' => 'rails/health#show', as: :rails_health_check

  mount Sidekiq::Web => '/sidekiq' if Rails.env.development?

  root 'forecasts#show'
  get '/forecasts', to: 'forecasts#show', as: :forecasts
end

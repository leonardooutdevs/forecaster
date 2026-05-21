Rails.application.routes.draw do
  get 'up' => 'rails/health#show', as: :rails_health_check

  root 'forecasts#show'
  get '/forecasts', to: 'forecasts#show', as: :forecasts
end

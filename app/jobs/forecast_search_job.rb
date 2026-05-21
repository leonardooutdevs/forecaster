class ForecastSearchJob < ApplicationJob
  def perform(channel_token, address, hint, session_id)
    Forecast::Search.call(channel_token, address, hint, session_id)
  end
end

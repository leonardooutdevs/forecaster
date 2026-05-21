class ForecastsController < ApplicationController
  MAX_INPUT_LENGTH = 200
  SUBSCRIPTION_GRACE = 0.6.seconds

  def show
    @recent_searches = _recent_searches_safe
    @searching = _searching?
    return unless @searching

    ForecastSearchJob
      .set(wait: SUBSCRIPTION_GRACE)
      .perform_later(@channel_token, _address_param, _zip_param, session.id.to_s)
  end

  private

  def _recent_searches_safe
    RecentSearches::List.call(session.id.to_s)
  rescue Redis::BaseConnectionError => e
    Rails.logger.warn("Recent searches Redis unavailable, returning empty list: #{e.class}")
    []
  end

  def _searching?
    _address_param.present? || _zip_param.present?
  end

  def _address_param
    params[:address].to_s.strip[0, MAX_INPUT_LENGTH]
  end

  def _zip_param
    params[:zip].to_s.strip[0, MAX_INPUT_LENGTH]
  end
end

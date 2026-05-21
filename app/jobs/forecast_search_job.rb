class ForecastSearchJob < ApplicationJob
  CACHE_TTL = 30.minutes

  JobContext = Data.define(:channel, :address, :session_id)

  WEATHER_ERRORS = {
    Weather::Fetch::InvalidLocationError => :invalid_location,
    Weather::Fetch::AllProvidersFailed => :weather_service_unavailable
  }.freeze

  def perform(channel_token, address, hint, session_id)
    context = JobContext.new(channel: "forecast:#{channel_token}", address: address, session_id: session_id)
    location = _resolve(address, hint)
    return _broadcast_unresolvable(context) unless location

    _broadcast_city(context, location)
    _fetch_and_broadcast(context, location)
  end

  private

  def _resolve(address, hint)
    location = ResolveLocation.call(address, hint)
    return unless location

    enriched = LocationEnricher.call(location)
    enriched.latitude ? enriched : nil
  end

  def _broadcast_unresolvable(context)
    Turbo::StreamsChannel.broadcast_replace_to(
      context.channel, target: 'forecast_result', partial: 'forecasts/error_card',
                       locals: { error: :unresolvable_address, address: context.address }
    )
  end

  def _broadcast_city(context, location)
    Turbo::StreamsChannel.broadcast_replace_to(
      context.channel, target: 'forecast_city_slot', partial: 'forecasts/city',
                       locals: { location: location }
    )
  end

  def _fetch_and_broadcast(context, location)
    result = CacheableFetcher.call(location.zip_code.digits, CACHE_TTL) { Weather::Fetch.call(location) }
    _broadcast_weather(context, result)
    _broadcast_extended(context, result.data)
    _register_and_broadcast_pills(context, location, result.data.current_celsius)
  rescue *WEATHER_ERRORS.keys => e
    _broadcast_weather_error(context, WEATHER_ERRORS.fetch(e.class))
  end

  def _register_and_broadcast_pills(context, location, current_celsius)
    label = context.address.presence || location.zip_code.digits
    RecentSearches::Add.call(context.session_id, label, current_celsius)
    _broadcast_recent_pills(context)
  rescue Redis::BaseConnectionError => e
    Rails.logger.warn("Recent searches Redis unavailable, skipping pills update: #{e.class}")
  end

  def _broadcast_recent_pills(context)
    Turbo::StreamsChannel.broadcast_update_to(
      context.channel, target: 'recent_pills_container', partial: 'forecasts/recent_pills',
                       locals: { searches: RecentSearches::List.call(context.session_id) }
    )
  end

  def _broadcast_weather(context, result)
    Turbo::StreamsChannel.broadcast_replace_to(
      context.channel, target: 'forecast_weather_slot', partial: 'forecasts/weather',
                       locals: { forecast: result.data, from_cache: result.from_cache }
    )
  end

  def _broadcast_extended(context, forecast)
    Turbo::StreamsChannel.broadcast_replace_to(
      context.channel, target: 'forecast_extended_slot', partial: 'forecasts/extended',
                       locals: { forecast: forecast }
    )
  end

  def _broadcast_weather_error(context, error)
    Turbo::StreamsChannel.broadcast_replace_to(
      context.channel, target: 'forecast_weather_slot', partial: 'forecasts/error_inline',
                       locals: { error: error }
    )
  end
end

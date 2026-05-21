module Forecast
  class Search < ApplicationService
    CACHE_TTL = 30.minutes

    Context = Data.define(:channel, :address, :session_id)

    WEATHER_ERRORS = {
      Weather::Fetch::InvalidLocationError => :invalid_location,
      Weather::Fetch::AllProvidersFailed => :weather_service_unavailable
    }.freeze

    def initialize(channel_token, address, hint, session_id)
      @context = Context.new(channel: "forecast:#{channel_token}", address: address, session_id: session_id)
      @hint = hint
    end

    def call
      location = _resolve
      return _broadcast_unresolvable unless location

      _broadcast_city(location)
      _fetch_and_broadcast(location)
    end

    private

    attr_reader :context, :hint

    def _resolve
      ResolveLocation.call(context.address, hint)
                     &.then { LocationEnricher.call(it) }
                     &.then { it if it.latitude }
    end

    def _broadcast_unresolvable
      Turbo::StreamsChannel.broadcast_replace_to(
        context.channel, target: 'forecast_result', partial: 'forecasts/error_card',
                         locals: { error: :unresolvable_address, address: context.address }
      )
    end

    def _broadcast_city(location)
      Turbo::StreamsChannel.broadcast_replace_to(
        context.channel, target: 'forecast_city_slot', partial: 'forecasts/city',
                         locals: { location: location }
      )
    end

    def _fetch_and_broadcast(location)
      result = CacheableFetcher.call(location.zip_code.digits, CACHE_TTL) { Weather::Fetch.call(location) }
      _broadcast_weather(result)
      _broadcast_extended(result.data)
      _register_and_broadcast_pills(location, result.data.current_celsius)
    rescue *WEATHER_ERRORS.keys => e
      _broadcast_weather_error(WEATHER_ERRORS.fetch(e.class))
    end

    def _register_and_broadcast_pills(location, current_celsius)
      label = context.address.presence || location.zip_code.digits
      RecentSearches::Add.call(context.session_id, label, current_celsius)
      _broadcast_recent_pills
    rescue Redis::BaseConnectionError => e
      Rails.logger.warn("Recent searches Redis unavailable, skipping pills update: #{e.class}")
    end

    def _broadcast_recent_pills
      Turbo::StreamsChannel.broadcast_update_to(
        context.channel, target: 'recent_pills_container', partial: 'forecasts/recent_pills',
                         locals: { searches: RecentSearches::List.call(context.session_id) }
      )
    end

    def _broadcast_weather(result)
      Turbo::StreamsChannel.broadcast_replace_to(
        context.channel, target: 'forecast_weather_slot', partial: 'forecasts/weather',
                         locals: { forecast: result.data, from_cache: result.from_cache }
      )
    end

    def _broadcast_extended(forecast)
      Turbo::StreamsChannel.broadcast_replace_to(
        context.channel, target: 'forecast_extended_slot', partial: 'forecasts/extended',
                         locals: { forecast: forecast }
      )
    end

    def _broadcast_weather_error(error)
      Turbo::StreamsChannel.broadcast_replace_to(
        context.channel, target: 'forecast_weather_slot', partial: 'forecasts/error_inline',
                         locals: { error: error }
      )
    end
  end
end

class ForecastQuery < ApplicationService
  Result = Data.define(:forecast, :from_cache, :error)

  TTL = 30.minutes

  def initialize(address, hint)
    @address = address
    @hint = hint
  end

  def call
    return _empty if _blank_input?

    location = ResolveLocation.call(address, hint)
    return _error(:unresolvable_address) unless location

    _fetch(location)
  end

  private

  attr_reader :address, :hint

  def _blank_input?
    address.to_s.strip.empty? && hint.to_s.strip.empty?
  end

  def _empty
    Result.new(forecast: nil, from_cache: false, error: nil)
  end

  def _error(symbol)
    Result.new(forecast: nil, from_cache: false, error: symbol)
  end

  def _fetch(location)
    cached = CacheableFetcher.call(location.zip_code.digits, TTL) { Weather::Fetch.call(location) }
    Result.new(forecast: cached.data, from_cache: cached.from_cache, error: nil)
  rescue Weather::Fetch::InvalidLocationError
    _error(:invalid_location)
  rescue Weather::Fetch::AllProvidersFailed
    _error(:weather_service_unavailable)
  end
end

class LocationEnricher < ApplicationService
  VIACEP_URL = 'https://viacep.com.br/ws'.freeze
  VIACEP_TIMEOUT = 5
  COUNTRY_SUFFIX = { us: 'USA', br: 'Brazil' }.freeze

  def initialize(location)
    @location = location
  end

  def call
    return location if location.latitude

    enriched = _from_geocoder || _from_viacep
    enriched || location
  end

  private

  attr_reader :location

  def _from_geocoder
    result = Geocoder.search(_country_query).first
    _build(result) if result&.latitude
  rescue Geocoder::Error
    nil
  end

  def _from_viacep
    return unless location.zip_code.br?

    payload = _viacep_payload
    return unless payload && payload['localidade']

    _build(_geocode_city(payload))
  end

  def _country_query
    suffix = COUNTRY_SUFFIX.fetch(location.zip_code.format)
    "#{location.zip_code.digits}, #{suffix}"
  end

  def _viacep_payload
    url = "#{VIACEP_URL}/#{location.zip_code.digits}/json/"
    response = RestClient::Request.execute(method: :get, url: url, timeout: VIACEP_TIMEOUT)
    JSON.parse(response.body)
  rescue StandardError
    nil
  end

  def _geocode_city(payload)
    Geocoder.search("#{payload['localidade']}, #{payload['uf']}, Brazil").first
  rescue Geocoder::Error
    nil
  end

  def _build(geocoder_result)
    return nil unless geocoder_result&.latitude

    ResolveLocation::Location.new(
      zip_code: location.zip_code,
      latitude: geocoder_result.latitude,
      longitude: geocoder_result.longitude
    )
  end
end

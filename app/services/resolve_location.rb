class ResolveLocation < ApplicationService
  ZIP_PATTERNS = [/\b\d{5}-?\d{3}\b/, /\b\d{5}\b/].freeze
  FORMAT_BY_LENGTH = { 5 => :us, 8 => :br }.freeze

  ZipCode = Data.define(:digits, :format) do
    def us? = format == :us
    def br? = format == :br
  end

  Location = Data.define(:zip_code, :latitude, :longitude)

  def initialize(address, hint)
    @address = address
    @hint = hint
  end

  def call
    _from_hint || _from_regex || _from_geocoder
  end

  private

  attr_reader :address, :hint

  def _from_hint
    _wrap(_parse_zip(hint))
  end

  def _from_regex
    matched = ZIP_PATTERNS.lazy.map { |pattern| address.to_s.match(pattern) }.find(&:itself)
    return unless matched

    _wrap(_parse_zip(matched[0]))
  end

  def _from_geocoder
    result = _geocode
    return unless result

    zip = _parse_zip(result.postal_code) || _zip_from_reverse(result)
    Location.new(zip_code: zip, latitude: result.latitude, longitude: result.longitude) if zip
  end

  def _zip_from_reverse(forward)
    reverse = Geocoder.search([forward.latitude, forward.longitude]).first
    _parse_zip(reverse&.postal_code)
  rescue Geocoder::Error
    nil
  end

  def _wrap(zip_code)
    return unless zip_code

    Location.new(zip_code:, latitude: nil, longitude: nil)
  end

  def _geocode
    return if address.to_s.strip.empty?

    Geocoder.search(address).first
  rescue Geocoder::Error
    nil
  end

  def _parse_zip(raw)
    digits = raw.to_s.gsub(/\D/, '')
    format = FORMAT_BY_LENGTH[digits.length]
    ZipCode.new(digits:, format:) if format
  end
end

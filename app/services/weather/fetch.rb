module Weather
  class Fetch < ApplicationService
    CONDITIONS = %i[clear cloudy rain snow storm fog unknown].freeze

    Forecast = Data.define(
      :current_celsius,
      :high_celsius,
      :low_celsius,
      :current_condition,
      :extended
    )

    ForecastDay = Data.define(:date, :high_celsius, :low_celsius, :condition)

    class Skippable < StandardError
    end

    class InvalidLocationError < StandardError
    end

    class AllProvidersFailed < StandardError
    end

    PROVIDER_CHAIN = [OpenMeteo, OpenWeatherMap].freeze

    def initialize(location)
      @location = location
    end

    def call
      _try_chain(PROVIDER_CHAIN.dup)
    end

    private

    attr_reader :location

    def _try_chain(remaining)
      provider = remaining.shift
      raise AllProvidersFailed unless provider

      _try_provider(provider) || _try_chain(remaining)
    end

    def _try_provider(provider)
      provider.call(location)
    rescue Skippable
      nil
    rescue RestClient::Exception => e
      _classify(e)
    end

    def _classify(error)
      raise InvalidLocationError if error.respond_to?(:http_code) && error.http_code.to_s.start_with?('4')

      nil
    end
  end
end

module Weather
  class Fetch
    class OpenWeatherMap < ApplicationService
      class NotConfigured < Skippable
      end

      URL = 'https://api.openweathermap.org/data/2.5/weather'.freeze
      TIMEOUT_SECONDS = 5
      COUNTRY_BY_FORMAT = { us: 'us', br: 'br' }.freeze

      CONDITION_BY_FULL_CODE = {
        800 => :clear,
        801 => :cloudy, 802 => :cloudy, 803 => :cloudy, 804 => :cloudy
      }.freeze

      CONDITION_BY_FIRST_DIGIT = {
        2 => :storm,
        3 => :rain,
        5 => :rain,
        6 => :snow,
        7 => :fog
      }.freeze

      def initialize(location)
        @location = location
      end

      def call
        raise NotConfigured if _api_key.blank?

        _build(JSON.parse(_request.body))
      end

      private

      attr_reader :location

      def _api_key
        ENV.fetch('OWM_API_KEY', nil)
      end

      def _request
        RestClient::Request.execute(
          method: :get,
          url: URL,
          headers: { params: _query_params },
          timeout: TIMEOUT_SECONDS
        )
      end

      def _query_params
        {
          zip: "#{location.zip_code.digits},#{COUNTRY_BY_FORMAT.fetch(location.zip_code.format)}",
          appid: _api_key,
          units: 'metric'
        }
      end

      def _build(body)
        main = body['main']
        Forecast.new(
          current_celsius: main['temp'],
          high_celsius: main['temp_max'],
          low_celsius: main['temp_min'],
          current_condition: _condition(body.dig('weather', 0, 'id')),
          extended: []
        )
      end

      def _condition(code)
        CONDITION_BY_FULL_CODE[code] || CONDITION_BY_FIRST_DIGIT[code / 100] || :unknown
      end
    end
  end
end

module Weather
  class Fetch
    class OpenMeteo < ApplicationService
      class MissingCoordinates < Skippable
      end

      URL = 'https://api.open-meteo.com/v1/forecast'.freeze
      TIMEOUT_SECONDS = 5

      CONDITION_BY_WMO_CODE = {
        0 => :clear,
        1 => :cloudy, 2 => :cloudy, 3 => :cloudy,
        45 => :fog, 48 => :fog,
        51 => :rain, 53 => :rain, 55 => :rain,
        56 => :rain, 57 => :rain,
        61 => :rain, 63 => :rain, 65 => :rain,
        66 => :rain, 67 => :rain,
        71 => :snow, 73 => :snow, 75 => :snow, 77 => :snow,
        80 => :rain, 81 => :rain, 82 => :rain,
        85 => :snow, 86 => :snow,
        95 => :storm, 96 => :storm, 99 => :storm
      }.freeze

      def initialize(location)
        @location = location
      end

      def call
        raise MissingCoordinates if location.latitude.nil? || location.longitude.nil?

        _build(JSON.parse(_request.body))
      end

      private

      attr_reader :location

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
          latitude: location.latitude,
          longitude: location.longitude,
          current: 'temperature_2m,weather_code',
          daily: 'temperature_2m_max,temperature_2m_min,weather_code',
          timezone: 'auto',
          forecast_days: 7
        }
      end

      def _build(body)
        Forecast.new(
          current_celsius: body.dig('current', 'temperature_2m'),
          high_celsius: body.dig('daily', 'temperature_2m_max', 0),
          low_celsius: body.dig('daily', 'temperature_2m_min', 0),
          current_condition: _condition(body.dig('current', 'weather_code')),
          extended: _extended_days(body)
        )
      end

      def _extended_days(body)
        daily = body['daily']
        (1...daily['time'].length).map { |index| _day_at(daily, index) }
      end

      def _day_at(daily, index)
        ForecastDay.new(
          date: Date.parse(daily['time'][index]),
          high_celsius: daily['temperature_2m_max'][index],
          low_celsius: daily['temperature_2m_min'][index],
          condition: _condition(daily['weather_code'][index])
        )
      end

      def _condition(code)
        CONDITION_BY_WMO_CODE.fetch(code, :unknown)
      end
    end
  end
end

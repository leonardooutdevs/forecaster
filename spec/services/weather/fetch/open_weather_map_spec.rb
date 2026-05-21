require 'rails_helper'

RSpec.describe Weather::Fetch::OpenWeatherMap do
  describe '.call' do
    describe 'call' do
      subject(:result) { described_class.call(location) }

      let(:zip) { ResolveLocation::ZipCode.new(digits: '10036', format: :us) }
      let(:location) { ResolveLocation::Location.new(zip_code: zip, latitude: 40.758, longitude: -73.985) }
      let(:fixture) { Rails.root.join('spec/fixtures/open_weather_map_response.json').read }

      around do |example|
        original = ENV.fetch('OWM_API_KEY', nil)
        ENV['OWM_API_KEY'] = 'test-key'
        example.run
        ENV['OWM_API_KEY'] = original
      end

      context 'when the API returns a complete payload for a US zip' do
        before do
          stub_request(:get, 'https://api.openweathermap.org/data/2.5/weather')
            .with(query: hash_including('zip' => '10036,us', 'appid' => 'test-key'))
            .to_return(status: 200, body: fixture, headers: { 'Content-Type' => 'application/json' })
        end

        it 'returns the current temperature parsed from the payload' do
          expect(result.current_celsius).to eq(18.3)
        end

        it 'returns the daily high temperature' do
          expect(result.high_celsius).to eq(22.5)
        end

        it 'returns the daily low temperature' do
          expect(result.low_celsius).to eq(14.2)
        end

        it 'maps OWM weather code 500 to :rain' do
          expect(result.current_condition).to eq(:rain)
        end

        it 'returns an empty extended forecast (fallback degradation)' do
          expect(result.extended).to eq([])
        end
      end

      context 'when the location is a BR zip' do
        let(:br_zip) { ResolveLocation::ZipCode.new(digits: '01304001', format: :br) }
        let(:location) { ResolveLocation::Location.new(zip_code: br_zip, latitude: nil, longitude: nil) }

        before do
          stub_request(:get, 'https://api.openweathermap.org/data/2.5/weather')
            .with(query: hash_including('zip' => '01304001,br', 'appid' => 'test-key'))
            .to_return(status: 200, body: fixture, headers: { 'Content-Type' => 'application/json' })
        end

        it 'uses the br country code in the query' do
          expect(result.current_celsius).to eq(18.3)
        end
      end

      context 'when OWM_API_KEY is missing' do
        before { ENV.delete('OWM_API_KEY') }

        it 'raises NotConfigured without calling the API' do
          expect { result }.to raise_error(described_class::NotConfigured)
        end
      end

      context 'when the API returns a 5xx error' do
        before do
          stub_request(:get, 'https://api.openweathermap.org/data/2.5/weather')
            .with(query: hash_including('appid' => 'test-key'))
            .to_return(status: 503, body: '')
        end

        it 'lets the RestClient exception propagate' do
          expect { result }.to raise_error(RestClient::Exception)
        end
      end

      context 'when the API returns a 4xx error' do
        before do
          stub_request(:get, 'https://api.openweathermap.org/data/2.5/weather')
            .with(query: hash_including('appid' => 'test-key'))
            .to_return(status: 401, body: '')
        end

        it 'lets the RestClient exception propagate' do
          expect { result }.to raise_error(RestClient::Exception)
        end
      end

      context 'when OWM returns an unknown weather code' do
        let(:custom_body) do
          payload = JSON.parse(fixture)
          payload['weather'][0]['id'] = 100
          payload.to_json
        end

        before do
          stub_request(:get, 'https://api.openweathermap.org/data/2.5/weather')
            .with(query: hash_including('appid' => 'test-key'))
            .to_return(status: 200, body: custom_body, headers: { 'Content-Type' => 'application/json' })
        end

        it 'maps the condition to :unknown' do
          expect(result.current_condition).to eq(:unknown)
        end
      end

      context 'when OWM returns weather code 800 (clear)' do
        let(:custom_body) do
          payload = JSON.parse(fixture)
          payload['weather'][0]['id'] = 800
          payload.to_json
        end

        before do
          stub_request(:get, 'https://api.openweathermap.org/data/2.5/weather')
            .with(query: hash_including('appid' => 'test-key'))
            .to_return(status: 200, body: custom_body, headers: { 'Content-Type' => 'application/json' })
        end

        it 'maps the condition to :clear' do
          expect(result.current_condition).to eq(:clear)
        end
      end

      context 'when OWM returns weather code 802 (cloudy)' do
        let(:custom_body) do
          payload = JSON.parse(fixture)
          payload['weather'][0]['id'] = 802
          payload.to_json
        end

        before do
          stub_request(:get, 'https://api.openweathermap.org/data/2.5/weather')
            .with(query: hash_including('appid' => 'test-key'))
            .to_return(status: 200, body: custom_body, headers: { 'Content-Type' => 'application/json' })
        end

        it 'maps the condition to :cloudy' do
          expect(result.current_condition).to eq(:cloudy)
        end
      end

      context 'when OWM returns weather code 600 (snow)' do
        let(:custom_body) do
          payload = JSON.parse(fixture)
          payload['weather'][0]['id'] = 600
          payload.to_json
        end

        before do
          stub_request(:get, 'https://api.openweathermap.org/data/2.5/weather')
            .with(query: hash_including('appid' => 'test-key'))
            .to_return(status: 200, body: custom_body, headers: { 'Content-Type' => 'application/json' })
        end

        it 'maps the condition to :snow' do
          expect(result.current_condition).to eq(:snow)
        end
      end

      context 'when OWM returns weather code 200 (thunderstorm)' do
        let(:custom_body) do
          payload = JSON.parse(fixture)
          payload['weather'][0]['id'] = 200
          payload.to_json
        end

        before do
          stub_request(:get, 'https://api.openweathermap.org/data/2.5/weather')
            .with(query: hash_including('appid' => 'test-key'))
            .to_return(status: 200, body: custom_body, headers: { 'Content-Type' => 'application/json' })
        end

        it 'maps the condition to :storm' do
          expect(result.current_condition).to eq(:storm)
        end
      end

      context 'when OWM returns weather code 700 (fog/mist)' do
        let(:custom_body) do
          payload = JSON.parse(fixture)
          payload['weather'][0]['id'] = 700
          payload.to_json
        end

        before do
          stub_request(:get, 'https://api.openweathermap.org/data/2.5/weather')
            .with(query: hash_including('appid' => 'test-key'))
            .to_return(status: 200, body: custom_body, headers: { 'Content-Type' => 'application/json' })
        end

        it 'maps the condition to :fog' do
          expect(result.current_condition).to eq(:fog)
        end
      end
    end
  end
end

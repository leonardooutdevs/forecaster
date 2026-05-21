require 'rails_helper'

RSpec.describe Weather::Fetch::OpenMeteo do
  describe '.call' do
    describe 'call' do
      subject(:result) { described_class.call(location) }

      let(:zip) { ResolveLocation::ZipCode.new(digits: '10036', format: :us) }
      let(:location) { ResolveLocation::Location.new(zip_code: zip, latitude: 40.758, longitude: -73.985) }
      let(:fixture) { Rails.root.join('spec/fixtures/open_meteo_response.json').read }

      context 'when the API returns a complete payload' do
        before do
          stub_request(:get, 'https://api.open-meteo.com/v1/forecast')
            .with(query: hash_including('latitude' => '40.758', 'longitude' => '-73.985'))
            .to_return(status: 200, body: fixture, headers: { 'Content-Type' => 'application/json' })
        end

        it 'returns a Forecast with the parsed current temperature' do
          expect(result.current_celsius).to eq(18.3)
        end

        it 'returns the current condition normalized from WMO code 1' do
          expect(result.current_condition).to eq(:cloudy)
        end

        it 'returns the high temperature from the first daily entry' do
          expect(result.high_celsius).to eq(22.5)
        end

        it 'returns the low temperature from the first daily entry' do
          expect(result.low_celsius).to eq(14.2)
        end

        it 'returns 6 extended days (skipping the current day)' do
          expect(result.extended.length).to eq(6)
        end

        it 'maps WMO weather code 0 to :clear in the extended forecast' do
          expect(result.extended.find { |day| day.condition == :clear }).not_to be_nil
        end

        it 'maps WMO weather code 61 to :rain in the extended forecast' do
          expect(result.extended.find { |day| day.condition == :rain }).not_to be_nil
        end

        it 'maps WMO weather code 95 to :storm in the extended forecast' do
          expect(result.extended.find { |day| day.condition == :storm }).not_to be_nil
        end
      end

      context 'when latitude or longitude is missing from the location' do
        let(:location) { ResolveLocation::Location.new(zip_code: zip, latitude: nil, longitude: nil) }

        it 'raises MissingCoordinates so the orchestrator can fall back' do
          expect { result }.to raise_error(described_class::MissingCoordinates)
        end
      end

      context 'when the API returns a 5xx error' do
        before do
          stub_request(:get, 'https://api.open-meteo.com/v1/forecast')
            .with(query: hash_including('latitude' => '40.758'))
            .to_return(status: 503, body: '')
        end

        it 'lets the RestClient exception propagate' do
          expect { result }.to raise_error(RestClient::Exception)
        end
      end

      context 'when the API returns a 4xx error' do
        before do
          stub_request(:get, 'https://api.open-meteo.com/v1/forecast')
            .with(query: hash_including('latitude' => '40.758'))
            .to_return(status: 400, body: '')
        end

        it 'lets the RestClient exception propagate' do
          expect { result }.to raise_error(RestClient::Exception)
        end
      end

      context 'when the API times out' do
        before do
          stub_request(:get, 'https://api.open-meteo.com/v1/forecast')
            .with(query: hash_including('latitude' => '40.758'))
            .to_timeout
        end

        it 'lets the timeout propagate' do
          expect { result }.to raise_error(RestClient::Exception)
        end
      end

      context 'when WMO code is unknown' do
        let(:custom_body) do
          fixture_hash = JSON.parse(fixture)
          fixture_hash['current']['weather_code'] = 999
          fixture_hash.to_json
        end

        before do
          stub_request(:get, 'https://api.open-meteo.com/v1/forecast')
            .with(query: hash_including('latitude' => '40.758'))
            .to_return(status: 200, body: custom_body, headers: { 'Content-Type' => 'application/json' })
        end

        it 'maps the current condition to :unknown' do
          expect(result.current_condition).to eq(:unknown)
        end
      end
    end
  end
end

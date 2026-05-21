require 'rails_helper'

RSpec.describe Weather::Fetch do
  describe '.call' do
    describe 'call' do
      subject(:result) { described_class.call(location) }

      let(:zip) { ResolveLocation::ZipCode.new(digits: '10036', format: :us) }
      let(:location) { ResolveLocation::Location.new(zip_code: zip, latitude: 40.758, longitude: -73.985) }
      let(:open_meteo_fixture) { Rails.root.join('spec/fixtures/open_meteo_response.json').read }
      let(:owm_fixture) { Rails.root.join('spec/fixtures/open_weather_map_response.json').read }

      around do |example|
        original = ENV.fetch('OWM_API_KEY', nil)
        ENV['OWM_API_KEY'] = 'test-key'
        example.run
        ENV['OWM_API_KEY'] = original
      end

      context 'when the primary provider succeeds' do
        before do
          stub_request(:get, %r{api\.open-meteo\.com/v1/forecast})
            .to_return(status: 200, body: open_meteo_fixture, headers: { 'Content-Type' => 'application/json' })
        end

        it 'returns a Forecast from Open-Meteo' do
          expect(result.current_celsius).to eq(18.3)
        end

        it 'does not call the OpenWeatherMap fallback' do
          result
          expect(WebMock).not_to have_requested(:get, /openweathermap/)
        end
      end

      context 'when the primary returns 5xx and the fallback succeeds' do
        before do
          stub_request(:get, %r{api\.open-meteo\.com/v1/forecast}).to_return(status: 503, body: '')
          stub_request(:get, %r{api\.openweathermap\.org/data/2\.5/weather})
            .to_return(status: 200, body: owm_fixture, headers: { 'Content-Type' => 'application/json' })
        end

        it 'returns a Forecast from OpenWeatherMap' do
          expect(result.current_celsius).to eq(18.3)
        end
      end

      context 'when the primary times out and the fallback succeeds' do
        before do
          stub_request(:get, %r{api\.open-meteo\.com/v1/forecast}).to_timeout
          stub_request(:get, %r{api\.openweathermap\.org/data/2\.5/weather})
            .to_return(status: 200, body: owm_fixture, headers: { 'Content-Type' => 'application/json' })
        end

        it 'returns a Forecast from the fallback' do
          expect(result.current_celsius).to eq(18.3)
        end
      end

      context 'when the primary returns 4xx' do
        before do
          stub_request(:get, %r{api\.open-meteo\.com/v1/forecast}).to_return(status: 400, body: '')
        end

        it 'raises InvalidLocationError without trying the fallback' do
          expect { result }.to raise_error(described_class::InvalidLocationError)
        end

        it 'does not call the fallback' do
          begin
            result
          rescue described_class::InvalidLocationError
            # expected
          end
          expect(WebMock).not_to have_requested(:get, /openweathermap/)
        end
      end

      context 'when the location lacks coordinates' do
        let(:location) { ResolveLocation::Location.new(zip_code: zip, latitude: nil, longitude: nil) }

        before do
          stub_request(:get, %r{api\.openweathermap\.org/data/2\.5/weather})
            .to_return(status: 200, body: owm_fixture, headers: { 'Content-Type' => 'application/json' })
        end

        it 'skips OpenMeteo and falls back to OpenWeatherMap' do
          expect(result.current_celsius).to eq(18.3)
        end
      end

      context 'when both providers fail with 5xx' do
        before do
          stub_request(:get, %r{api\.open-meteo\.com/v1/forecast}).to_return(status: 503, body: '')
          stub_request(:get, %r{api\.openweathermap\.org/data/2\.5/weather}).to_return(status: 503, body: '')
        end

        it 'raises AllProvidersFailed' do
          expect { result }.to raise_error(described_class::AllProvidersFailed)
        end
      end

      context 'when the primary fails with 5xx and OWM_API_KEY is missing' do
        before do
          ENV.delete('OWM_API_KEY')
          stub_request(:get, %r{api\.open-meteo\.com/v1/forecast}).to_return(status: 503, body: '')
        end

        it 'raises AllProvidersFailed without calling OWM' do
          expect { result }.to raise_error(described_class::AllProvidersFailed)
        end

        it 'does not call OWM endpoint' do
          begin
            result
          rescue described_class::AllProvidersFailed
            # expected
          end
          expect(WebMock).not_to have_requested(:get, /openweathermap/)
        end
      end
    end
  end
end

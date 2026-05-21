require 'rails_helper'

RSpec.describe ForecastQuery do
  describe '.call' do
    describe 'call' do
      subject(:result) { described_class.call(address, hint) }

      let(:zip) { ResolveLocation::ZipCode.new(digits: '94103', format: :us) }
      let(:location) { ResolveLocation::Location.new(zip_code: zip, latitude: 40.0, longitude: -73.0) }
      let(:forecast) do
        Weather::Fetch::Forecast.new(
          current_celsius: 18.3,
          high_celsius: 22.5,
          low_celsius: 14.2,
          current_condition: :cloudy,
          extended: []
        )
      end

      context 'when both address and hint are blank' do
        let(:address) { '' }
        let(:hint) { nil }

        it 'returns an empty Result with nil forecast and nil error' do
          expect(result).to eq(described_class::Result.new(forecast: nil, from_cache: false, error: nil))
        end

        it 'does not call ResolveLocation' do
          allow(ResolveLocation).to receive(:call)
          result
          expect(ResolveLocation).not_to have_received(:call)
        end
      end

      context 'when the address resolves and the forecast fetch succeeds (cache miss)' do
        let(:address) { 'Mission St 94103' }
        let(:hint) { nil }

        before do
          allow(ResolveLocation).to receive(:call).with(address, hint).and_return(location)
          allow(Weather::Fetch).to receive(:call).with(location).and_return(forecast)
        end

        it 'returns a Result carrying the forecast' do
          expect(result.forecast).to eq(forecast)
        end

        it 'marks the result as not from cache' do
          expect(result.from_cache).to be false
        end

        it 'returns no error' do
          expect(result.error).to be_nil
        end
      end

      context 'when the same zip is queried twice within the TTL window' do
        let(:address) { 'Mission St 94103' }
        let(:hint) { nil }

        before do
          allow(ResolveLocation).to receive(:call).and_return(location)
          allow(Weather::Fetch).to receive(:call).and_return(forecast)
          described_class.call(address, hint)
        end

        it 'returns the cached forecast on the second call' do
          expect(result.forecast).to eq(forecast)
        end

        it 'marks the second result as from cache' do
          expect(result.from_cache).to be true
        end

        it 'only calls Weather::Fetch once across both invocations' do
          result
          expect(Weather::Fetch).to have_received(:call).once
        end
      end

      context 'when the address cannot be resolved to a zip' do
        let(:address) { 'gibberish' }
        let(:hint) { nil }

        before { allow(ResolveLocation).to receive(:call).and_return(nil) }

        it 'returns a Result with :unresolvable_address error' do
          expect(result.error).to eq(:unresolvable_address)
        end

        it 'does not call Weather::Fetch' do
          allow(Weather::Fetch).to receive(:call)
          result
          expect(Weather::Fetch).not_to have_received(:call)
        end
      end

      context 'when Weather::Fetch raises InvalidLocationError' do
        let(:address) { 'Mission St 94103' }
        let(:hint) { nil }

        before do
          allow(ResolveLocation).to receive(:call).and_return(location)
          allow(Weather::Fetch).to receive(:call).and_raise(Weather::Fetch::InvalidLocationError)
        end

        it 'returns a Result with :invalid_location error' do
          expect(result.error).to eq(:invalid_location)
        end

        it 'does not cache the failure' do
          result
          expect(Rails.cache.read(zip.digits)).to be_nil
        end
      end

      context 'when Weather::Fetch raises AllProvidersFailed' do
        let(:address) { 'Mission St 94103' }
        let(:hint) { nil }

        before do
          allow(ResolveLocation).to receive(:call).and_return(location)
          allow(Weather::Fetch).to receive(:call).and_raise(Weather::Fetch::AllProvidersFailed)
        end

        it 'returns a Result with :weather_service_unavailable error' do
          expect(result.error).to eq(:weather_service_unavailable)
        end

        it 'does not cache the failure' do
          result
          expect(Rails.cache.read(zip.digits)).to be_nil
        end
      end
    end
  end
end

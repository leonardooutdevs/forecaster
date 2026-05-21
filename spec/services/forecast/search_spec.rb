require 'rails_helper'

RSpec.describe Forecast::Search do
  describe '.call' do
    describe 'call' do
      subject(:result) { described_class.call('abc123', 'Times Square, NY', '', 'sess_123') }

      let(:channel) { 'forecast:abc123' }
      let(:zip_code) { ResolveLocation::ZipCode.new(digits: '10036', format: :us) }
      let(:location) { ResolveLocation::Location.new(zip_code: zip_code, latitude: 40.0, longitude: -74.0) }
      let(:forecast_day) do
        Weather::Fetch::ForecastDay.new(
          date: Date.new(2026, 5, 22), high_celsius: 24.0, low_celsius: 15.0, condition: :clear
        )
      end
      let(:forecast) do
        Weather::Fetch::Forecast.new(
          current_celsius: 18.3, high_celsius: 22.5, low_celsius: 14.2,
          current_condition: :cloudy, extended: [forecast_day]
        )
      end
      let(:cached_result) { CacheableFetcher::Result.new(data: forecast, from_cache: false) }

      before do
        allow(Turbo::StreamsChannel).to receive(:broadcast_replace_to)
        allow(Turbo::StreamsChannel).to receive(:broadcast_update_to)
        allow(RecentSearches::Add).to receive(:call)
        allow(RecentSearches::List).to receive(:call).and_return([])
        allow(LocationEnricher).to receive(:call).and_return(location)
      end

      context 'when the address resolves and weather succeeds' do
        before do
          allow(ResolveLocation).to receive(:call).and_return(location)
          allow(CacheableFetcher).to receive(:call).and_return(cached_result)
          result
        end

        it do
          expect(Turbo::StreamsChannel).to have_received(:broadcast_replace_to)
            .with(channel, hash_including(target: 'forecast_city_slot', partial: 'forecasts/city'))
        end

        it do
          expect(Turbo::StreamsChannel).to have_received(:broadcast_replace_to)
            .with(channel, hash_including(target: 'forecast_weather_slot', partial: 'forecasts/weather'))
        end

        it do
          expect(Turbo::StreamsChannel).to have_received(:broadcast_replace_to)
            .with(channel, hash_including(target: 'forecast_extended_slot', partial: 'forecasts/extended'))
        end

        it { expect(RecentSearches::Add).to have_received(:call).with('sess_123', 'Times Square, NY', 18.3) }
      end

      context 'when the cache is hit' do
        let(:cached_result) { CacheableFetcher::Result.new(data: forecast, from_cache: true) }

        before do
          allow(ResolveLocation).to receive(:call).and_return(location)
          allow(CacheableFetcher).to receive(:call).and_return(cached_result)
          result
        end

        it do
          expect(Turbo::StreamsChannel).to have_received(:broadcast_replace_to)
            .with(channel, hash_including(locals: hash_including(from_cache: true)))
        end
      end

      context 'when LocationEnricher returns a location still missing coordinates' do
        let(:no_coords) { ResolveLocation::Location.new(zip_code: zip_code, latitude: nil, longitude: nil) }

        before do
          allow(ResolveLocation).to receive(:call).and_return(no_coords)
          allow(LocationEnricher).to receive(:call).and_return(no_coords)
          result
        end

        it do
          expect(Turbo::StreamsChannel).to have_received(:broadcast_replace_to)
            .with(channel, hash_including(target: 'forecast_result', partial: 'forecasts/error_card'))
        end

        it { expect(RecentSearches::Add).not_to have_received(:call) }
      end

      context 'when the address cannot be resolved' do
        before do
          allow(ResolveLocation).to receive(:call).and_return(nil)
          result
        end

        it do
          expect(Turbo::StreamsChannel).to have_received(:broadcast_replace_to)
            .with(channel, hash_including(target: 'forecast_result', partial: 'forecasts/error_card'))
        end

        it { expect(RecentSearches::Add).not_to have_received(:call) }
      end

      context 'when the weather providers all fail' do
        before do
          allow(ResolveLocation).to receive(:call).and_return(location)
          allow(CacheableFetcher).to receive(:call).and_raise(Weather::Fetch::AllProvidersFailed)
          result
        end

        it do
          expect(Turbo::StreamsChannel).to have_received(:broadcast_replace_to).with(
            channel,
            hash_including(target: 'forecast_weather_slot', partial: 'forecasts/error_inline',
                           locals: hash_including(error: :weather_service_unavailable))
          )
        end

        it { expect(RecentSearches::Add).not_to have_received(:call) }
      end

      context 'when the location is invalid for weather lookup' do
        before do
          allow(ResolveLocation).to receive(:call).and_return(location)
          allow(CacheableFetcher).to receive(:call).and_raise(Weather::Fetch::InvalidLocationError)
          result
        end

        it do
          expect(Turbo::StreamsChannel).to have_received(:broadcast_replace_to).with(
            channel,
            hash_including(partial: 'forecasts/error_inline', locals: hash_including(error: :invalid_location))
          )
        end
      end

      context 'when RecentSearches::Add hits a Redis connection error' do
        before do
          allow(ResolveLocation).to receive(:call).and_return(location)
          allow(CacheableFetcher).to receive(:call).and_return(cached_result)
          allow(RecentSearches::Add).to receive(:call).and_raise(Redis::CannotConnectError)
          allow(Rails.logger).to receive(:warn)
          result
        end

        it { expect(Rails.logger).to have_received(:warn).with(/Recent searches Redis unavailable/) }
      end

      context 'when two searches run with different channel tokens' do
        before do
          allow(ResolveLocation).to receive(:call).and_return(location)
          allow(CacheableFetcher).to receive(:call).and_return(cached_result)
          described_class.call('xyz789', 'Times Square, NY', '', 'sess_123')
        end

        it do
          expect(Turbo::StreamsChannel).to have_received(:broadcast_replace_to)
            .with('forecast:xyz789', hash_including(target: 'forecast_city_slot'))
        end
      end
    end
  end
end

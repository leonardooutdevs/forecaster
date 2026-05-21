require 'rails_helper'

RSpec.describe ForecastsController do
  describe 'GET show' do
    subject(:show_request) { get '/forecasts', params: params }

    let(:params) { {} }
    let(:zip) { ResolveLocation::ZipCode.new(digits: '10036', format: :us) }
    let(:forecast_day) do
      Weather::Fetch::ForecastDay.new(
        date: Date.new(2026, 5, 22),
        high_celsius: 24.0,
        low_celsius: 15.0,
        condition: :clear
      )
    end
    let(:forecast) do
      Weather::Fetch::Forecast.new(
        current_celsius: 18.3,
        high_celsius: 22.5,
        low_celsius: 14.2,
        current_condition: :cloudy,
        extended: [forecast_day]
      )
    end

    context 'when no params are given (initial state)' do
      let(:result) { ForecastQuery::Result.new(forecast: nil, from_cache: false, error: nil) }

      before do
        allow(ForecastQuery).to receive(:call).and_return(result)
        show_request
      end

      it { expect(response).to have_http_status(:ok) }
      it { expect(response.body).to include(I18n.t('forecasts.form.address_label')) }
      it { expect(response.body).not_to include(I18n.t('forecasts.result.current_temperature')) }
      it { expect(response.body).not_to include(I18n.t('forecasts.errors.unresolvable_address')) }
    end

    context 'when the forecast resolves and is fresh (cache miss)' do
      let(:params) { { address: 'Times Square, NY 10036' } }
      let(:result) { ForecastQuery::Result.new(forecast: forecast, from_cache: false, error: nil) }

      before do
        allow(ForecastQuery).to receive(:call).and_return(result)
        show_request
      end

      it { expect(response).to have_http_status(:ok) }
      it { expect(response.body).to include('18.3') }
      it { expect(response.body).to include('22.5') }
      it { expect(response.body).to include('14.2') }
      it { expect(response.body).to include(I18n.t('forecasts.conditions.cloudy')) }
      it { expect(response.body).not_to include(I18n.t('forecasts.result.cache_indicator')) }
    end

    context 'when the forecast comes from cache' do
      let(:params) { { address: 'Times Square, NY 10036' } }
      let(:result) { ForecastQuery::Result.new(forecast: forecast, from_cache: true, error: nil) }

      before do
        allow(ForecastQuery).to receive(:call).and_return(result)
        show_request
      end

      it { expect(response.body).to include(I18n.t('forecasts.result.cache_indicator')) }
    end

    context 'when the address cannot be resolved' do
      let(:params) { { address: 'asdfgh' } }
      let(:result) { ForecastQuery::Result.new(forecast: nil, from_cache: false, error: :unresolvable_address) }

      before do
        allow(ForecastQuery).to receive(:call).and_return(result)
        show_request
      end

      it { expect(response).to have_http_status(:ok) }
      it { expect(response.body).to include(I18n.t('forecasts.errors.unresolvable_address')) }
      it { expect(response.body).to include('asdfgh') }
    end

    context 'when the weather service is unavailable' do
      let(:params) { { address: 'Times Square, NY 10036' } }
      let(:result) { ForecastQuery::Result.new(forecast: nil, from_cache: false, error: :weather_service_unavailable) }

      before do
        allow(ForecastQuery).to receive(:call).and_return(result)
        show_request
      end

      it { expect(response.body).to include(I18n.t('forecasts.errors.weather_service_unavailable')) }
    end

    context 'when input length exceeds the max' do
      let(:long_address) { 'a' * 500 }
      let(:params) { { address: long_address } }
      let(:result) { ForecastQuery::Result.new(forecast: nil, from_cache: false, error: :unresolvable_address) }

      before do
        allow(ForecastQuery).to receive(:call).and_return(result)
        show_request
      end

      it { expect(ForecastQuery).to have_received(:call).with('a' * described_class::MAX_INPUT_LENGTH, '') }
    end
  end
end

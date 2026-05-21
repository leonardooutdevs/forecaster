require 'rails_helper'

RSpec.describe ForecastsController do
  describe 'GET show' do
    subject(:show_request) { get '/forecasts', params: params }

    let(:params) { {} }

    context 'when no params are given' do
      it { expect { show_request }.not_to have_enqueued_job(ForecastSearchJob) }

      context 'when rendering the empty state' do
        before { show_request }

        it { expect(response).to have_http_status(:ok) }
        it { expect(response.body).to include(I18n.t('forecasts.form.address_label')) }
        it { expect(response.body).not_to include('forecast_result') }
      end
    end

    context 'when an address is given' do
      let(:params) { { address: 'Times Square, NY' } }

      it do
        expect { show_request }.to have_enqueued_job(ForecastSearchJob)
          .with(an_instance_of(String), 'Times Square, NY', '', an_instance_of(String))
      end

      context 'when rendering the searching state' do
        before { show_request }

        it { expect(response).to have_http_status(:ok) }
        it { expect(response.body).to include('forecast_result') }
        it { expect(response.body).to include('forecast_city_slot') }
        it { expect(response.body).to include('forecast_weather_slot') }
      end
    end

    context 'when only a zip hint is given' do
      let(:params) { { zip: '10036' } }

      it do
        expect { show_request }.to have_enqueued_job(ForecastSearchJob)
          .with(an_instance_of(String), '', '10036', an_instance_of(String))
      end
    end

    context 'when address exceeds max input length' do
      let(:long_address) { 'a' * 500 }
      let(:params) { { address: long_address } }
      let(:expected_address) { 'a' * described_class::MAX_INPUT_LENGTH }

      it do
        expect { show_request }.to have_enqueued_job(ForecastSearchJob)
          .with(an_instance_of(String), expected_address, '', an_instance_of(String))
      end
    end

    context 'when both address and zip are blank strings' do
      let(:params) { { address: '   ', zip: '   ' } }

      it { expect { show_request }.not_to have_enqueued_job(ForecastSearchJob) }
    end

    context 'when Redis is unreachable while reading recent searches' do
      before do
        allow(RecentSearches::List).to receive(:call).and_raise(Redis::CannotConnectError)
        allow(Rails.logger).to receive(:warn)
        show_request
      end

      it { expect(response).to have_http_status(:ok) }
      it { expect(Rails.logger).to have_received(:warn).with(/Recent searches Redis unavailable/) }
    end
  end
end

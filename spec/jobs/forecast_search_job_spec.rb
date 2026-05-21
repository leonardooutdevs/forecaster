require 'rails_helper'

RSpec.describe ForecastSearchJob do
  describe '.perform_now' do
    describe 'perform' do
      subject(:perform) { described_class.perform_now('abc123', 'Times Square, NY', '', 'sess_123') }

      before do
        allow(Forecast::Search).to receive(:call)
        perform
      end

      it { expect(Forecast::Search).to have_received(:call).with('abc123', 'Times Square, NY', '', 'sess_123') }
    end
  end
end

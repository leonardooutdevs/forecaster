require 'rails_helper'

RSpec.describe Turbo::StreamsChannel do
  describe 'broadcast isolation between channel tokens' do
    let(:target_channel) { 'forecast:abc123' }
    let(:other_channel) { 'forecast:xyz789' }
    let(:payload) { { target: 'forecast_city_slot', html: '<p>New York</p>' } }

    context 'when broadcasting to a specific channel' do
      it do
        expect { described_class.broadcast_replace_to(target_channel, **payload) }
          .to have_broadcasted_to(target_channel).from_channel(described_class)
      end
    end

    context 'when broadcasting to a different channel' do
      it do
        expect { described_class.broadcast_replace_to(target_channel, **payload) }
          .not_to have_broadcasted_to(other_channel).from_channel(described_class)
      end
    end
  end
end

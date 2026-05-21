require 'rails_helper'

RSpec.describe RecentSearches::Entry do
  describe '.new' do
    subject(:value) { described_class.new(address: address, current_celsius: 18.3, timestamp: timestamp) }

    let(:address) { 'Times Square' }
    let(:timestamp) { Time.zone.at(1_716_300_000) }

    context 'when accessing readers' do
      it { expect(value.address).to eq('Times Square') }
    end

    context 'when comparing two equal values' do
      let(:other) { described_class.new(address: address, current_celsius: 18.3, timestamp: timestamp) }

      it { expect(value).to eq(other) }
    end

    context 'when comparing two different values' do
      let(:other) { described_class.new(address: 'Brooklyn', current_celsius: 18.3, timestamp: timestamp) }

      it { expect(value).not_to eq(other) }
    end
  end
end

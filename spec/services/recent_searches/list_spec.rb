require 'rails_helper'

RSpec.describe RecentSearches::List do
  describe '.call' do
    describe 'call' do
      subject(:result) { described_class.call(session_id) }

      let(:session_id) { "test_#{SecureRandom.hex(8)}" }
      let(:key) { "forecaster:recents:#{session_id}" }
      let(:hash_key) { "forecaster:recents:#{session_id}:temps" }

      def seed(address:, celsius:, score:)
        RecentSearches::POOL.with do |r|
          r.zadd(key, score, address)
          r.hset(hash_key, address, celsius)
        end
      end

      context 'when session_id is blank' do
        let(:session_id) { '' }

        it { expect(result).to eq([]) }
      end

      context 'when the session has no entries' do
        it { expect(result).to eq([]) }
      end

      context 'when the session has 3 entries in chronological order' do
        let(:base_time) { Time.current.to_f }

        before do
          seed(address: 'first',  celsius: 10.0, score: base_time - 30)
          seed(address: 'second', celsius: 11.0, score: base_time - 20)
          seed(address: 'third',  celsius: 12.0, score: base_time - 10)
        end

        it { expect(result.map(&:address)).to eq(%w[third second first]) }
      end

      context 'when an entry has a celsius value' do
        before { seed(address: 'Brooklyn', celsius: 22.7, score: Time.current.to_f) }

        it { expect(result.first.current_celsius).to eq(22.7) }
      end

      context 'when result is capped at the configured max' do
        let(:base_time) { Time.current.to_f }

        before do
          10.times { |i| seed(address: "addr#{i}", celsius: 10.0, score: base_time - i) }
        end

        it { expect(result.size).to eq(5) }
      end
    end
  end
end

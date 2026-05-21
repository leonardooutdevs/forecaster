require 'rails_helper'

RSpec.describe RecentSearches::Add do
  describe '.call' do
    describe 'call' do
      subject(:result) { described_class.call(session_id, address, celsius) }

      let(:session_id) { "test_#{SecureRandom.hex(8)}" }
      let(:address) { 'Times Square, NY' }
      let(:celsius) { 18.5 }
      let(:key) { "forecaster:recents:#{session_id}" }
      let(:hash_key) { "forecaster:recents:#{session_id}:temps" }

      def with_redis(&)
        RecentSearches::POOL.with(&)
      end

      context 'when session_id is blank' do
        let(:session_id) { '' }

        before { result }

        it { expect(with_redis { |r| r.exists?(key) }).to be(false) }
      end

      context 'when adding to a session with 4 entries' do
        before do
          with_redis { |r| 4.times { |i| r.zadd(key, Time.current.to_f - (i + 1), "addr#{i}") } }
          result
        end

        it { expect(with_redis { |r| r.zcard(key) }).to eq(5) }
      end

      context 'when adding to a session with 5 entries' do
        before do
          with_redis { |r| 5.times { |i| r.zadd(key, Time.current.to_f - (i + 1), "addr#{i}") } }
          result
        end

        it { expect(with_redis { |r| r.zcard(key) }).to eq(5) }
      end

      context 'when adding the same address twice' do
        before do
          described_class.call(session_id, address, celsius)
          result
        end

        it { expect(with_redis { |r| r.zcard(key) }).to eq(1) }
      end

      context 'when called sets a 24h TTL on both zset and hash keys' do
        before { result }

        it 'sets TTL on zset and hash keys', :aggregate_failures do
          with_redis do |r|
            expect(r.ttl(key)).to be_between(1, 86_400)
            expect(r.ttl(hash_key)).to be_between(1, 86_400)
          end
        end
      end

      context 'when the same address is added with a different temperature' do
        before do
          described_class.call(session_id, address, 10.0)
          described_class.call(session_id, address, 25.0)
        end

        it 'updates the stored temperature instead of duplicating the entry', :aggregate_failures do
          with_redis do |r|
            expect(r.zcard(key)).to eq(1)
            expect(r.hget(hash_key, address)).to eq('25.0')
          end
        end
      end
    end
  end
end

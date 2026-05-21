require 'rails_helper'

RSpec.describe CacheableFetcher do
  describe '.call' do
    describe 'call' do
      subject(:result) { described_class.call(key, ttl) { block_value } }

      let(:key) { 'forecast:94103' }
      let(:ttl) { 30.minutes }
      let(:block_value) { { temperature: 18.3 } }

      context 'when the cache is empty' do
        it 'returns a Result with the freshly computed data' do
          expect(result.data).to eq(block_value)
        end

        it 'marks the result as not from cache' do
          expect(result.from_cache).to be false
        end

        it 'persists the data in the cache for subsequent reads' do
          result
          expect(Rails.cache.read(key)).to eq(block_value)
        end
      end

      context 'when the cache already has a value for the key' do
        let(:cached_value) { { temperature: 99.9 } }

        before { Rails.cache.write(key, cached_value, expires_in: ttl) }

        it 'returns a Result with the cached data' do
          expect(result.data).to eq(cached_value)
        end

        it 'marks the result as from cache' do
          expect(result.from_cache).to be true
        end

        it 'does not invoke the block' do
          expect { described_class.call(key, ttl) { raise 'block should not be called' } }.not_to raise_error
        end
      end

      context 'when the block raises an error' do
        subject(:run) { described_class.call(key, ttl) { raise 'boom' } }

        it 'propagates the error' do
          expect { run }.to raise_error('boom')
        end

        it 'does not persist anything in the cache' do
          begin
            run
          rescue StandardError
            # expected
          end
          expect(Rails.cache.read(key)).to be_nil
        end
      end
    end
  end
end

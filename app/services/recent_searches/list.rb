module RecentSearches
  class List < ApplicationService
    def initialize(session_id)
      @session_id = session_id
    end

    def call
      return [] if session_id.blank?

      POOL.with { |redis| _read(redis) }
    end

    private

    attr_reader :session_id

    def _read(redis)
      members = redis.zrevrange(_zset_key, 0, MAX_ENTRIES - 1, with_scores: true)
      return [] if members.empty?

      temps = redis.hmget(_hash_key, members.map(&:first))
      members.zip(temps).map { |(address, score), temp| _entry(address, temp, score) }
    end

    def _entry(address, temp, score)
      Entry.new(address: address, current_celsius: temp.to_f, timestamp: Time.zone.at(score))
    end

    def _zset_key
      "#{KEY_PREFIX}#{session_id}"
    end

    def _hash_key
      "#{KEY_PREFIX}#{session_id}:temps"
    end
  end
end

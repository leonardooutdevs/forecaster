module RecentSearches
  class Add < ApplicationService
    def initialize(session_id, address, current_celsius)
      @session_id = session_id
      @address = address
      @current_celsius = current_celsius
    end

    def call
      return if session_id.blank?

      POOL.with { |redis| _write(redis) }
    end

    private

    attr_reader :session_id, :address, :current_celsius

    def _write(redis)
      redis.zadd(_zset_key, Time.current.to_f, address)
      redis.hset(_hash_key, address, current_celsius)
      redis.zremrangebyrank(_zset_key, 0, -(MAX_ENTRIES + 1))
      _expire_keys(redis)
    end

    def _expire_keys(redis)
      [_zset_key, _hash_key].each { |key| redis.expire(key, TTL_SECONDS) }
    end

    def _zset_key
      "#{KEY_PREFIX}#{session_id}"
    end

    def _hash_key
      "#{KEY_PREFIX}#{session_id}:temps"
    end
  end
end

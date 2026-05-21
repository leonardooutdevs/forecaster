require 'connection_pool'

module RecentSearches
  MAX_ENTRIES = 5
  TTL_SECONDS = 86_400
  KEY_PREFIX = 'forecaster:recents:'.freeze
  POOL_SIZE = 5

  POOL = ConnectionPool.new(size: POOL_SIZE) do
    Redis.new(url: ENV.fetch('REDIS_RECENTS_URL', 'redis://localhost:6379/3'))
  end

  Entry = Data.define(:address, :current_celsius, :timestamp)
end

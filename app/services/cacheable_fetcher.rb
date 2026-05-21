class CacheableFetcher < ApplicationService
  Result = Data.define(:data, :from_cache)

  def initialize(key, ttl, &block)
    @key = key
    @ttl = ttl
    @block = block
  end

  def call
    cached = Rails.cache.read(key)
    return Result.new(data: cached, from_cache: true) if cached

    fresh = block.call
    Rails.cache.write(key, fresh, expires_in: ttl)
    Result.new(data: fresh, from_cache: false)
  end

  private

  attr_reader :key, :ttl, :block
end

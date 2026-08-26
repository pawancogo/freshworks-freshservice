# frozen_string_literal: true

module DocumentGenerator
  class TempStorage
    attr_accessor :id

    def initialize(id)
      self.id = id
    end

    def store(key, value)
      BaseRedis.add_to_hash(redis_key, key.to_s, value)
      BaseRedis.set_expiry(redis_key, expiry)
    end

    def fetch(key = nil)
      return BaseRedis.get_full_hash(redis_key) if key.blank?

      BaseRedis.get_value_from_hash_key(redis_key, key)
    end

    private

    def redis_key
      "TEMP_STORAGE_#{Account.current.id}_#{id}"
    end

    def expiry
      3.days.to_i
    end
  end
end

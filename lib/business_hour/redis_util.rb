# frozen_string_literal: true
module BusinessHour
  class RedisUtil
    extend Redis::SortedSetRedis
    extend Itil::OthersRedis

    class << self
      def update(key, value, expriry = nil)
        multi_add_in_sorted_set_redis(key, value, expriry)
      end

      def remove(key, value)
        multi_delete_from_sorted_set_redis(key, value)
      end

      def zrangebyscore(key, start_value, end_value)
        get_others_sorted_key(key, start_value, end_value)
      end

      def fetch_members(key)
        get_all_members_of_sorted_set_redis_without_score(key)
      end
    end
  end
end

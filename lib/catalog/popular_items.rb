# frozen_string_literal: true
module Catalog
  class PopularItems
    def initialize
      @account = Account.current
    end

    def self.ids
      Catalog::PopularItems.new.ids
    end

    def ids
      enqueue_cache_refresh
      (from_cache || refresh_cache_and_fetch).keys
    end

    def about_to_expire?
      BaseRedis.get_expiry(popular_item_key) < 1.day.to_i
    end

    def from_db
      @_from_db ||= @account
          .requested_catalog_items.where('created_at >= ?', 1.month.ago)
          .group(:item_id)
          .order(Arel.sql('COUNT(*) DESC'))
          .count
    end

    def enqueue_cache_refresh
      return unless about_to_expire?
      @account.refresh_popular_items
    end

    def refresh_cache_and_fetch
      refresh_cache
      from_db
    end

    def refresh_cache
      BaseRedis.set_key_and_expiry(popular_item_key, from_db.to_json, 2.days.to_i)
    end

    def from_cache
      output = BaseRedis.get_key(popular_item_key)
      JSON.parse(output) if output
    end

    def popular_item_key
      Redis::RedisKeys::POPULAR_ITEMS % {account_id: @account.id}
    end
  end
end

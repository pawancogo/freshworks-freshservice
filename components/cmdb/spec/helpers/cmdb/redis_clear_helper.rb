# frozen_string_literal: true

module Cmdb
  module RedisClearHelper
    def remove_total_asset_key(account)
      remove_others_redis_key(Itil::RedisKeys::TOTAL_ASSETS % { account_id: account.id })
    end
  end
end

# frozen_string_literal: true
module ServiceObjects
  module Catalog
    class CategoryMoveInProgressChecker < ApplicationService
      def initialize(account: ::Account.current)
        @account = account
      end

      def call
        !!category_movement_key
      end

      private

      def category_movement_key
        @category_update_in_progress ||= BaseRedis.get_key(redis_key)
      end

      def redis_key
        ::Itil::RedisKeys::CATALOG_CATEGORY_MOVE % {account_id: @account.id}
      end
    end
  end
end

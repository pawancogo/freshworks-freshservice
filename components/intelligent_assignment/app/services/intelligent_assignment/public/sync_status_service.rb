# frozen_string_literal: true

module IntelligentAssignment
  module Public
    class SyncStatusService < ApplicationService
      attr_reader :account_id

      def initialize(account_id)
        @account_id = account_id
      end

      def call
        sync_in_progress?
      end

      private

      def sync_in_progress?
        redis_key = Itil::RedisKeys::ROUTE_IQ_MIGRATION_IN_PROGRESS % { account_id: account_id }
        BaseRedis.get_key(redis_key).present?
      end
    end
  end
end

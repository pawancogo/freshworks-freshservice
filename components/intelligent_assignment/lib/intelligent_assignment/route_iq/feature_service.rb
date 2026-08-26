# frozen_string_literal: true

module IntelligentAssignment
  module RouteIq
    class FeatureService
      attr_reader :account_id

      def initialize(account_id)
        @account_id = account_id
      end

      def sync_to_route_iq_service
        redis_key = Itil::RedisKeys::ROUTE_IQ_DATA_DROP
        data_exists = BaseRedis.sorted_key_exists(redis_key, account_id)
        BaseRedis.remove_others_sorted_key(redis_key, account_id)
        IntelligentAssignment::Public::PolicyDataManageService.execute(operation: 'create', account: ::Account.current) unless data_exists
        set_migration_flag unless data_exists
        begin
          IntelligentAssignment::Public::AccountService.execute(operation: 'create', migrate_data: !data_exists)
        rescue => e
          IntelligentAssignment::Logger.log_error(exception: e, description: "Route-IQ data sync failed for create account", current_account_id: account_id)
          raise e
        end
      end

      private

      def set_migration_flag
        redis_key = Itil::RedisKeys::ROUTE_IQ_MIGRATION_IN_PROGRESS % { account_id: account_id }
        BaseRedis.set_key(redis_key, true)
      end
    end
  end
end

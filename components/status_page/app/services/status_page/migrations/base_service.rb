# frozen_string_literal: true

module StatusPage
  module Migrations
    class BaseService < ApplicationService
      include StatusPage::Migrations::Logging

      def initialize(fst_account_id:, import_status: {})
        @fst_account_id = fst_account_id
        @import_status = import_status
        @reader = DataHandlers::ReadService.new(fst_account_id: fst_account_id)
        @writer = DataHandlers::WriteService.new(fst_account_id: fst_account_id)
      end

      def call
        log_info("Started for FST account ID: #{fst_account_id}")
        if imported?
          log_info("Already imported for FST account ID: #{fst_account_id}")
          return
        end
        pre_migrate_setup
        migrate
        post_migrate_actions
        log_info("Completed for FST account ID: #{fst_account_id}")
      rescue Sidekiq::Shutdown => e
        handle_sidekiq_shutdown(e)
      rescue => e
        handle_exception(e)
      ensure
        ensure_migrate_cleanup
      end

      private

      attr_reader :fst_account_id, :import_status, :reader, :writer

      def pre_migrate_setup; end
      def migrate; end
      def post_migrate_actions; end
      def ensure_migrate_cleanup
        BaseRedis.set_expiry(id_mappings_redis_key, Constants::REDIS_EXPIRY)
      end

      def module_name; end

      def handle_sidekiq_shutdown(exception)
        log_info('Sidekiq is shutting down')
        raise exception
      end

      def handle_exception(exception)
        raise exception
      end

      def imported?
        import_status[module_name].present?
      end

      def imported_index
        import_status["#{module_name}_index"].to_i
      end

      def mark_imported
        BaseRedis.add_to_hash(redis_key, module_name, true)
      end

      def get_id_mappings
        BaseRedis.get_full_hash(id_mappings_redis_key)
      end

      def add_id_mappings(key, value)
        BaseRedis.add_to_hash(id_mappings_redis_key, key, value)
      end

      def set_id_mappings(mapping)
        BaseRedis.save_full_hash_in_key(id_mappings_redis_key, mapping)
      end

      def increment_imported_index
        BaseRedis.incr_value_of_hash_key(redis_key, "#{module_name}_index")
      end

      def delete_id_mappings
        BaseRedis.remove_key(id_mappings_redis_key)
      end

      def redis_key
        format(Redis::RedisKeys::FRESHSTATUS_MIGRATION_SYNC, account_id: current_account.id)
      end
    end
  end
end

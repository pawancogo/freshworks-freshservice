# frozen_string_literal: true

module StatusPage
  module Migrations
    class ImportService < BaseService
      def initialize(fst_account_id:)
        @fst_account_id = fst_account_id
      end

      private

      def pre_migrate_setup
        Current::StatusPage.fst_data_migration!
        EmailNotification.disable_notification(current_account)
      end

      def migrate
        AccountDataExportService.call(fst_account_id: fst_account_id)
        AgentsImportService.call(fst_account_id: fst_account_id, import_status: import_status)
        ServicesImportService.call(fst_account_id: fst_account_id, import_status: import_status)
        TicketsImportService.call(fst_account_id: fst_account_id, import_status: import_status)
        MaintenanceImportService.call(fst_account_id: fst_account_id, import_status: import_status)
        CannedResponsesImportService.call(fst_account_id: fst_account_id, import_status: import_status)
        EmailConfigsImportService.call(fst_account_id: fst_account_id, import_status: import_status)
      end

      def post_migrate_actions
        mark_imported
      end

      def ensure_migrate_cleanup
        expire_import_status
        EmailNotification.enable!(current_account)
      end

      def import_status
        @import_status ||= BaseRedis.get_full_hash(redis_key)
      end

      def expire_import_status
        BaseRedis.set_expiry(redis_key, REDIS_EXPIRY)
      end

      def module_name
        'base'
      end
    end
  end
end

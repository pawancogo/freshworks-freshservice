# frozen_string_literal: true

module Workload
  class DeleteFrHistoricalDataWorker < ImportFrHistoricalDataWorker
    sidekiq_options queue: :workload_migration

    # Will be made generic to remove all dependencies with respect to project tasks
    def perform(args = {})
      account = Account.current
      installed_app = account.installed_app_data('freshrelease')
      s3_file_path = "fs_fr_pm_data_bucket/#{Account.current.id}/account_deleted_project_issue_ids.csv"
      import_csv(s3_file_path) do |issue_row|
        begin
          ResourceCalendar.where(entity_id: issue_row['id'], entity_type: 'ProjectTask').delete_all if account.workload_management_enabled?
          installed_app.integrated_resources.where(remote_integratable_id: issue_row['key']).destroy_all if installed_app.present?
        rescue => e
          Rails.logger.info "Error deleting FR task in #{account.id}: #{issue_row['id']}, error: #{e.message}"
        end
      end
    end
  end
end

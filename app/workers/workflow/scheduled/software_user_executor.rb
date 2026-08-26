# frozen_string_literal: true
module Workflow
  module Scheduled
    class SoftwareUserExecutor < BaseExecutor
      sidekiq_options queue: :scheduled_workflow_software, retry: 0

      private

      def feature_enabled?(workflow)
        true
      end

      def evaluate_on_list(current_workspace, workflow, offset = 0, limit = MAX_LIMIT)
        Account.current.cmdb_application_users.joins([:application]).order(created_at: :desc, id: :desc).offset(offset).limit(limit)
      end

      def table_name(module_id)
        'cmdb_application_users'
      end
    end
  end
end

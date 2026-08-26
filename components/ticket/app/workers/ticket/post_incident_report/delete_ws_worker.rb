# frozen_string_literal: true

module Ticket
  module PostIncidentReport
    # Worker class responsible for deleting all PIRs associated to a given workspace.
    # This is invoked during workspace destroy scenario.
    class DeleteWsWorker < BaseWorker
      sidekiq_options queue: :pir_delete, retry: 3

      def self.enqueue(args)
        SidekiqWorker.enqueue(self, args)
      end

      def perform(args)
        workspace_id = args[:workspace_id]

        prefix = PostIncidentReport::Constants.workspace_path(account_id: Account.current.id, workspace_id: args[:workspace_id])

        Account.current.post_incident_reports.where(workspace_id: workspace_id).find_each(batch_size: 300) do |post_incident_report|
          # no callbacks are needed as S3 data deletion is the only callback defined.
          post_incident_report.delete
        end

        CloudAdapter::Storage.batch_delete_with_prefix(prefix, S3_CONFIG[:post_incident_reports_bucket])
      end
    end
  end
end

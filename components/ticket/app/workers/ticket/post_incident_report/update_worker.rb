# frozen_string_literal: true

module Ticket
  module PostIncidentReport
    # Worker class responsible for getting all the conversations, ticket context and creating a summary for the post-incident report.
    # This is invoked generate_summary action in the post_incident_reports controller.
    class UpdateWorker < BaseWorker
      sidekiq_options queue: :update_dependent_entities, retry: 1

      def perform(args)
        args = args.deep_symbolize_keys
        set_current_user(args)
        workspace = Account.current.workspaces.find_by(display_id: args[:workspace_id])
        return unless workspace
        workspace.make_current
        Workspace.current.post_incident_reports.where(post_incident_report_template_id: args[:template_id]).find_each(batch_size: 200) do |item|
          PostIncidentReport::UpdateService.call(item, args[:params])
        end
      end
    end
  end
end

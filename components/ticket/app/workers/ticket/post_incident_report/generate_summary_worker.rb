# frozen_string_literal: true

module Ticket
  module PostIncidentReport
    # Worker class responsible for getting all the conversations, ticket context and creating a summary for the post-incident report.
    # This is invoked generate_summary action in the post_incident_reports controller.
    class GenerateSummaryWorker < BaseWorker
      sidekiq_options queue: :freddy_pir, retry: 1

      def perform(args)
        args = args.deep_symbolize_keys
        GenerateSummaryService.new(args).call
      end
    end
  end
end

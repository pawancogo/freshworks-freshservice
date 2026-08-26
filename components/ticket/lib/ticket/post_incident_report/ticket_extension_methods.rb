# frozen_string_literal: true
module Ticket
  module PostIncidentReport
    module TicketExtensionMethods
      extend ActiveSupport::Concern

      included do
        after_update_commit :purge_post_incident_report, if: :mi_to_inc?
        after_destroy_commit :purge_post_incident_report_on_destroy, if: :major_incident?
      end

      private

      def purge_post_incident_report
        SidekiqWorker.enqueue(Ticket::PostIncidentReport::DeleteWorker, { ticket_id: id })
      end

      alias_method :purge_post_incident_report_on_destroy, :purge_post_incident_report
    end
  end
end

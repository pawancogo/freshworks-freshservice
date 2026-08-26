# frozen_string_literal: true

module Channel
  module Approvals
    class ApprovableSyncController < ApiApplicationController
      include Channel::Internal::InternalServicesConcern

      skip_before_action :after_load_object, only: %i[sync_status]

      def sync_status
        if approval_sets_waiting_on_approval_event?
          entity = @approvable.is_a?(Helpdesk::Ticket) ? @approvable.itil_ticket : @approvable
          Rails.logger.info("Skipping workflows execution as the current ticket is waiting on approval event. account_id: #{Account.current.id}, entity: #{@approvable.id}")
          # attr_accessor has been added in ticket and change models. Setting it would be sufficient to ensure, workflows are not enqueued, if approval sets are waiting
          # for approval event (https://github.com/freshdesk/itildesk/pull/27831/files)
          entity.skip_workflow_execution = true
        end
        @approvable.set_approval_status(params.dig(:approval_chain, :status).to_i, @approval)
        render_data({ success: true }, status: :accepted)
      end

      private

      def load_object
        parent_id = params.dig(:approval_chain, :approvable_id)
        parent_type = params.dig(:approval_chain, :approvable_type).demodulize.downcase
        @approvable = send("#{parent_type}_scoper").find_by(id: parent_id)
        render_data({ object_present: false }) if @approvable.blank?
        @approval = ::Approval::Record::Base.call(response: params[:approval]) if params[:approval]
      end

      def ticket_scoper
        Account.current.tickets.request_type_tickets
      end

      def change_scoper
        Account.current.itil_changes
      end

      def postincidentreport_scoper
        Account.current.post_incident_reports
      end

      def approval_sets_waiting_on_approval_event?
        return false if params.dig(:approval_chain, :status).to_i == ::Approval::Record::Base::APPROVAL_STATUS_ID_BY_KEY[:cancelled]

        params.dig(:approval_chain, :approval_sets).select { |approval_set| approval_set[:wf_event_id].present? }.any?
      end
    end
  end
end

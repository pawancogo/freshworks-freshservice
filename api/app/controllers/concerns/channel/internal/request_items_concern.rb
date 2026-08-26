# frozen_string_literal: true
module Channel
  module Internal
    module RequestItemsConcern
      extend ActiveSupport::Concern

      def build_ticket(params)
        ticket = current_account.service_requests.new(
          subject: CGI.unescapeHTML(params[:subject]).truncate(CommonConstants::MAX_TICKET_SUBJECT_LEN),
          cc_email: Helpdesk::Ticket.default_cc_hash,
          status: ::Ticket::TicketField::TicketStatus::OPEN,
          source: TicketConstants::SOURCE_KEYS_BY_TOKEN[:journey],
          priority: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:low],
          group_id: ensure_valid_agent_group_id,
          requester_id: params[:requester_id],
          workspace_id: ensure_valid_workspace_id
        )
        ticket.service_requested_for = set_requested_for
        ticket
      end

      def update_ticket(ticket)
        ticket.service_requested_for = set_requested_for
        ticket.status = params[:status] if params[:status].present?
        ticket
      end

      def scoper
        current_account.tickets
      end

      def ensure_valid_workspace_id
        params[:workspace_id] = Workspace::PRIMARY_WORKSPACE_DISPLAY_ID unless params[:workspace_id].present? && workspace_scoper.exists?(display_id: params[:workspace_id])
        params[:workspace_id]
      end

      def ensure_valid_agent_group_id
        params[:agent_group_id] = nil unless params[:agent_group_id].present? && group_scoper.exists?(id: params[:agent_group_id])
        params[:agent_group_id]
      end

      def set_requested_for
        user_scoper.find_by(id: params[:requested_for_id]) if params[:requested_for_id].present?
      end

      def user_scoper
        current_account.users
      end

      def workspace_scoper
        current_account.workspaces.visible
      end

      def group_scoper
        current_account.groups
      end
    end
  end
end

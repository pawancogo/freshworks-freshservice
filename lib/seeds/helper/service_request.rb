# frozen_string_literal: true

module Seeds
  module Helper
    module ServiceRequest
      def create_service_request(item_name, quantity, workspace_id = nil)
        # Find the catalog item ID (implemented in respective classes)
        catalog_item_id = find_catalog_item_id(item_name, workspace_id)
        return unless catalog_item_id

        # Create service request ticket
        ticket = create_service_request_ticket(item_name, workspace_id)
        return unless ticket

        # Create the requested item association
        create_requested_item(ticket, catalog_item_id, quantity)

        Rails.logger.info "Sample Data: Created service request '#{ticket.subject}' (ID: #{ticket.id})"
        ticket
      end

      private

      # To be implemented in respective classes (ITSM/MSP)
      def find_catalog_item_id(item_name, workspace_id = nil)
        raise NotImplementedError, "#{self.class} must implement find_catalog_item_id method"
      end

      def create_service_request_ticket(item_name, workspace_id)
        ticket_workspace_id = determine_ticket_workspace_id(workspace_id)

        Helpdesk::Ticket.seed(:account_id, :subject) do |t|
          t.account_id = current_account.id
          t.subject = "Request for #{current_user&.name} : #{item_name}"
          t.status = ::Ticket::TicketField::TicketStatus::OPEN
          t.source = ::TicketConstants::SOURCE_KEYS_BY_TOKEN[:portal]
          t.priority = ::TicketConstants::PRIORITY_KEYS_BY_TOKEN[:medium]
          t.ticket_type = ::TicketConstants::SERVICE_REQUEST
          t.requester_id = current_user&.id
          t.workspace_id = ticket_workspace_id
          t.cc_email = Helpdesk::Ticket.default_cc_hash
        end
      end

      def create_requested_item(ticket, catalog_item_id, quantity)
        Catalog::RequestedItem.seed(:account_id, :service_request_id) do |ri|
          ri.account_id = current_account.id
          ri.service_request_id = ticket.id
          ri.item_id = catalog_item_id
          ri.is_parent = true
          ri.quantity = quantity
          ri.stage = Catalog::RequestedItem::LOANER_REQUESTED_ITEM_STAGE_KEYS_BY_TOKEN[:requested]
          ri.requested_item_value_attributes = {}
        end
      end

      def determine_ticket_workspace_id(workspace_id)
        workspace_id || WorkspaceStrategies::Helpers::ServiceBot.fetch('fallback_workspace_id')
      end
    end
  end
end

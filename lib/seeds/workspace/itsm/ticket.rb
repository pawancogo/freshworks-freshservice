# frozen_string_literal: true

module Seeds
  module Workspace
    module Itsm
      class Ticket < Seeds::BaseFixture
        include Seeds::Helper::ServiceRequest

        def seed
          return if current_account.tickets.exists?
          create_ticket('What’s wrong with my email?', ::Ticket::TicketField::TicketStatus::OPEN, TicketConstants::PRIORITY_KEYS_BY_TOKEN[:low],
            "Hi Team, I have been unable to send any emails since this morning. What’s going on? Regards, #{current_user&.name}",
            "<div>Hi Team,<br/><br/>I have been unable to send any emails since this morning. What’s going on?<br/><br/>Regards,<br/> #{current_user&.name} </div>"
          )
          create_service_request('Logitech Wireless Mouse', 3)
          create_service_request('Dell Monitor', 1)
        end

        private

        def find_catalog_item_id(item_name, workspace_id = nil)
          # For ITSM, use current workspace catalog items
          current_workspace.catalog_items.where(name: item_name).pick(:id)
        end

        def current_user
          User.current
        end

        def current_workspace
          ::Workspace.primary_workspace.make_current
        end

        def create_ticket(subject, status, priority, description, description_html)
          ticket = Helpdesk::Ticket.seed(:account_id, :subject) do |t|
            t.account_id = current_account.id
            t.subject = subject
            t.email = current_user&.email
            t.status = status
            t.source = TicketConstants::SOURCE_KEYS_BY_TOKEN[:portal]
            t.priority = priority
            t.ticket_type = current_account.esm_cloud_type? ? TicketConstants::CASE : TicketConstants::INCIDENT
            t.cc_email = Helpdesk::Ticket.default_cc_hash
            t.workspace_id = ::Workspace::PRIMARY_WORKSPACE_DISPLAY_ID
          end

          # Ticket body separated to get ticket.requester in description in ITIL
          Helpdesk::TicketBody.seed(:account_id, :ticket_id) do |tb|
            tb.ticket_id = ticket.id
            tb.account_id = current_account.id
            tb.description = description
            tb.description_html = description_html
          end
        end
      end
    end
  end
end

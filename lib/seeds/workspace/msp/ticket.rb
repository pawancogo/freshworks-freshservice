# frozen_string_literal: true
module Seeds
  module Workspace
    module Msp
      class Ticket < Seeds::BaseFixture
        include Seeds::Helper::ServiceRequest

        SERVICE_REQUEST_PRODUCTS = [
          { name: 'Dell Monitor', quantity: 1 },
          { name: 'Logitech Wireless Mouse', quantity: 2 }
        ].freeze

        def seed
          return if current_account.tickets.exists?
          # Create sample incident tickets
          map_inc_ticket_data.each do |ticket_data|
            create_msp_inc_ticket(ticket_data[:subject], ticket_data[:status], ticket_data[:priority], ticket_data[:description], ticket_data[:description_html])
          end

          # Create sample service request tickets if service catalog is enabled
          return unless current_account.features_included?(:service_catalog)
          SERVICE_REQUEST_PRODUCTS.each do |product|
            create_service_request(product[:name], product[:quantity], ::Client::MSP_CLIENT_DISPLAY_ID)
          end
        end

        private

        def find_catalog_item_id(item_name, workspace_id = nil)
          # For MSP seeding, finding by name is sufficient since all seeded items
          # are created with MSP client applicability
          current_account.catalog_items.where(name: item_name).pick(:id)
        end

        def create_msp_inc_ticket(subject, status, priority, description, description_html)
          ticket = create_ticket(subject, status, priority)
          create_ticket_body(ticket, description, description_html)
        end

        def create_ticket(subject, status, priority)
          Helpdesk::Ticket.seed(:account_id, :subject) do |t|
            t.account_id = current_account.id
            t.subject = subject
            t.email = current_user&.email
            t.status = status
            t.priority = priority
            t.ticket_type = ::TicketConstants::INCIDENT
            t.cc_email = Helpdesk::Ticket.default_cc_hash
            t.workspace_id = ::Client::MSP_CLIENT_DISPLAY_ID # assign tickets to msp client, as the current user assigned here is agent.
          end
        end

        def create_ticket_body(ticket, description, description_html)
          Helpdesk::TicketBody.seed(:account_id, :ticket_id) do |tb|
            tb.ticket_id = ticket.id
            tb.account_id = current_account.id
            tb.description = description
            tb.description_html = description_html
          end
        end

        # three sample INC Tickets to be created for account mode: msp - https://freshworks.freshrelease.com/ws/FS/tasks/FS-238808.
        def map_inc_ticket_data
          [
            {
              subject: 'Internet Connectivity Issue',
              status: ::Ticket::TicketField::TicketStatus::OPEN,
              priority: ::TicketConstants::PRIORITY_KEYS_BY_TOKEN[:high],
              description: "Hi Team, Users are unable to connect to the internet since this morning. Regards, #{current_user&.name}",
              description_html: "<div>Hi Team,<br/><br/>Users are unable to connect to the internet since this morning.<br/><br/>Regards,<br/> #{current_user&.name}</div>"
            },
            {
              subject: 'Software Application Crash',
              status: ::Ticket::TicketField::TicketStatus::PENDING,
              priority: ::TicketConstants::PRIORITY_KEYS_BY_TOKEN[:medium],
              description: "Hi Team, The customer service application crashes when trying to access client records. Regards, #{current_user&.name}",
              description_html: "<div>Hi Team,<br/><br/>The customer service application crashes when trying to access client records.<br/><br/>Regards,<br/> #{current_user&.name}</div>"
            },
            {
              subject: 'Printer Not Working',
              status: ::Ticket::TicketField::TicketStatus::OPEN,
              priority: ::TicketConstants::PRIORITY_KEYS_BY_TOKEN[:low],
              description: "Hi Team, The printer in the HR department is not responding. Regards, #{current_user&.name}",
              description_html: "<div>Hi Team,<br/><br/>The printer in the HR department is not responding.<br/><br/>Regards,<br/> #{current_user&.name}</div>"
            }
          ]
        end
      end
    end
  end
end

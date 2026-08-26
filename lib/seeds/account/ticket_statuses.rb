# frozen_string_literal: true
module Seeds
  module Account
    class TicketStatuses < Seeds::BaseFixture
      def seed
        return if current_account.cloned_account?
        default_status_id = Helpdesk::TicketField.find_by(field_type: 'default_status')&.id
        ticket_status = build_ticket_statuses(ticket_status_data, default_status_id)
        Helpdesk::TicketStatus.import!(ticket_status, validate: false, on_duplicate_key_update: [:status_id])
      end

      private

      def ticket_status_data
        [
          { status_id: 2, name: 'Open', customer_display_name: 'Being Processed', stop_sla_timer: false, is_default: true },
          { status_id: 3, name: 'Pending', customer_display_name: 'Awaiting your Reply', stop_sla_timer: true, is_default: true },
          { status_id: 4, name: 'Resolved', customer_display_name: 'This ticket has been Resolved', stop_sla_timer: true, is_default: true },
          { status_id: 5, name: 'Closed', customer_display_name: 'This ticket has been Closed', stop_sla_timer: true, is_default: true }
        ]
      end

      def build_ticket_statuses(ticket_status_data, default_status_id)
        ticket_status = []
        i = 0
        while i < ticket_status_data.length
          f = ticket_status_data[i]
          field = Helpdesk::TicketStatus.new(
            status_id: f[:status_id],
            name: f[:name],
            customer_display_name: f[:customer_display_name],
            stop_sla_timer: f[:stop_sla_timer],
            is_default: f[:is_default],
            api_name: Helpdesk::TicketStatus.api_name_formator(f[:name]),
            position: i + 1
          )
          field.account_id = current_account.id
          field.ticket_field_id = default_status_id
          field.created_by = User.current.id
          field.updated_by = User.current.id
          ticket_status << field
          i += 1
        end
        ticket_status
      end
    end
  end
end

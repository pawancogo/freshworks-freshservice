# frozen_string_literal: true

module ServiceBot
  module A3CallbackHandlers
    module Msteams
      # Builds MS Teams adaptive-card action buttons for A3 static actions that render ticket UIs.
      module TicketActionButtons
        private

        def message_source_type
          first_message[:message_source_type].to_s
        end

        def action_buttons_enabled?
          return true if message_source_type == 'SHOW_SPECIFIC_TICKET'
          return show_my_tickets_requested_ticket_type? if message_source_type == 'SHOW_MY_TICKETS'
          false
        end

        def show_my_tickets_requested_ticket_type?
          annotation_request_ticket_type.to_s == 'requested'
        end

        def annotation_request_ticket_type
          body = system_action_annotation&.dig(:request, :body)
          parsed = parse_json_body(body)
          return unless parsed.is_a?(Hash)

          parsed.with_indifferent_access[:ticket_type]
        end

        def helpdesk_ticket_for_display_id(display_id)
          return if display_id.blank?

          Account.current.tickets.find_by(display_id: display_id.to_i)
        end

        def helpdesk_tickets_by_display_id(tickets_list)
          display_ids = tickets_list.filter_map do |ticket|
            ticket.with_indifferent_access[:id].presence&.to_i
          end.uniq
          return {} if display_ids.empty?

          Account.current.tickets.where(display_id: display_ids).index_by(&:display_id)
        end

        def ticket_action_buttons(helpdesk_ticket)
          return [] unless helpdesk_ticket && action_buttons_enabled?

          button_types = group_scope? ? [:group_conversation_reply] : [:conversation_reply, :ticket_approval_status]
          ServiceBot::Msteams::ButtonsHelper.new(params: { ticket: helpdesk_ticket }).construct_buttons_list(button_types)
        end
      end
    end
  end
end

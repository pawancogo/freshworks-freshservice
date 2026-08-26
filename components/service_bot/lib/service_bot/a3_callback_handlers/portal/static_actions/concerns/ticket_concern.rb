# frozen_string_literal: true

module ServiceBot
  module A3CallbackHandlers
    module Portal
      module StaticActions
        module Concerns
          module TicketConcern
            extend ActiveSupport::Concern

            TICKET_PATHS = [
              [:output, :result, :ticket],
              [:output, :result, :tickets]
            ].freeze

            private

            def tickets
              @_tickets ||= Array.wrap(extract_ticket_data).filter_map do |ticket|
                ticket.with_indifferent_access if ticket.is_a?(Hash) && ticket.present?
              end
            end

            def extract_ticket_data
              body = response_body
              return [] unless body.is_a?(Hash)

              TICKET_PATHS.lazy.filter_map { |path| body.dig(*path) }.first
            end

            def response_body
              parse_json_body(system_action_annotation&.dig(:response, :body))
            end

            def ticket_items
              tickets.map { |ticket| transform_ticket(ticket) }
            end

            def transform_ticket(ticket)
              {
                id: ticket[:id],
                display_id: ticket[:id],
                human_display_id: ticket[:human_display_id],
                title: ticket[:subject],
                status: ticket.dig(:status, :name),
                created_on: ticket[:created_at],
                status_id: ticket.dig(:status, :id),
                assigned_to: ticket.dig(:responder, :name) || unassigned_label,
                type: ticket[:ticket_type],
                url: ticket[:url],
                icon_url: ticket[:icon_url],
                priority: ticket.dig(:priority, :name),
                due_by: ticket[:due_by]
              }
            end

            def summary_text
              tickets.present? ? tickets_found_text : no_tickets_text
            end

            def mime_type
              tickets.present? ? 'card/tickets' : 'text/md'
            end

            def build_content
              {
                summary_text: summary_text,
                type: tickets_present_type,
                items: ticket_items
              }
            end

            def tickets_present?
              tickets.present?
            end

            def tickets_present_type
              tickets_present? ? 'ticket' : 'message'
            end

            def unassigned_label
              I18n.t('admin.skills.index.no_agent_label')
            end
          end
        end
      end
    end
  end
end

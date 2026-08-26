# frozen_string_literal: true

module ServiceBot
  module A3CallbackHandlers
    module Msteams
      # Wrapper concern for approval data extraction in A3 MS Teams handlers.
      module TicketApprovalsData
        TICKET_PATHS = [
          [:output, :result, :ticket],
          [:output, :result, :tickets]
        ].freeze

        APPROVAL_PATHS = [
          [:output, :result, :approvals]
        ].freeze

        private

        def annotation_response_body_hash
          parse_json_body(system_action_annotation&.dig(:response, :body))
        end

        def tickets
          body = annotation_response_body_hash
          return [] unless body.is_a?(Hash)

          raw = first_present_at_paths(body, TICKET_PATHS)
          return [] if raw.blank?

          normalize_wrapped_hashes(raw)
        end

        def get_approvals
          body = annotation_response_body_hash
          return [] unless body.is_a?(Hash)

          raw = first_present_at_paths(body, APPROVAL_PATHS)
          return [] if raw.blank?

          normalize_wrapped_hashes(raw)
        end

        def first_present_at_paths(body, paths)
          paths.lazy.map { |path| body.dig(*path) }.find(&:present?)
        end

        def normalize_wrapped_hashes(raw)
          Array.wrap(raw).filter_map do |record|
            record.with_indifferent_access if record.is_a?(Hash) && record.present?
          end
        end

        def ticket_hash_for_template(ticket)
          ticket = ticket.with_indifferent_access
          requested_items = Array.wrap(ticket[:requested_items]).filter_map { |item| requested_item_for_template(item) }
          {
            human_display_id: ticket[:human_display_id],
            display_id: ticket[:id].to_i,
            subject: ticket[:subject],
            icon_url: ticket[:icon_url],
            description_text_truncated: ticket[:description].to_s.truncate(ServiceBot::Constants::TRUNCATED_TEXT_SIZE).presence,
            status: ticket.dig(:status, :name).presence || ticket[:status].to_s.presence,
            priority: ticket.dig(:priority, :name).presence || ticket[:priority].to_s.presence,
            due_by: parse_iso_time_for_ticket_card(ticket[:due_by]),
            ticket_type: ticket[:ticket_type].to_s,
            show_requested_items: requested_items.any?,
            total_cost: ticket[:total_cost],
            requested_items_count: ticket[:requested_items_count].presence || requested_items.size,
            requested_items: requested_items
          }.compact
        end

        def requested_item_for_template(item)
          return nil unless item.is_a?(Hash)

          {
            name: item[:name],
            quantity: item[:quantity],
            price: item[:price] || item[:cost]
          }.compact.presence
        end

        def parse_iso_time_for_ticket_card(value)
          return Time.zone.now if value.blank?

          Time.zone.parse(value.to_s)
        rescue StandardError
          Time.zone.now
        end
      end
    end
  end
end

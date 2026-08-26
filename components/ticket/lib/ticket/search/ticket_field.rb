# frozen_string_literal: true
module Ticket
  module Search
    module TicketField
      class << self
        ASSOCIATION_FIELD_TYPES = %w(default_urgency default_priority default_impact).freeze

        def update_association?(ticket_field)
          ASSOCIATION_FIELD_TYPES.include?(ticket_field.field_type) && ticket_field.model_changes&.key?(:field_options) && ticket_field.send(:changed_option_ids).present?
        end

        def fetch_changed_option_ids(ticket_field)
          changed_ids = []
          previous_agent_choices, current_agent_choices = fetch_agent_choices(ticket_field.model_changes[:field_options].first), fetch_agent_choices(ticket_field.model_changes[:field_options].last)
          ticket_field.choices.each do |choice|
            option_id = choice[1]
            changed_ids << option_id unless previous_agent_choices[option_id].eql?(current_agent_choices[option_id])
          end
          changed_ids
        end

        def fetch_custom_write_params(ticket_field)
          {
            attribute: ticket_field.field_type,
            value: ticket_field.send(:changed_option_ids).join('$'),
            conditions: { tickets: { ticket_field.field_type => ["helpdesk_tickets.#{ticket_field.name} IN (?)", ticket_field.send(:changed_option_ids)] } }
          }
        end

        private

        def fetch_agent_choices(options)
          (options.present? && options['agent_choices'].present?) ? options['agent_choices'].each_with_object({}) { |i, hsh| hsh[i['option_id']] = i['value'] } : {}
        end
      end
    end
  end
end

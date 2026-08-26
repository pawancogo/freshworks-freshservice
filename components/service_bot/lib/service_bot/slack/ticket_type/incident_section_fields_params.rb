# frozen_string_literal: true

module ServiceBot
  module Slack
    module TicketType
      class IncidentSectionFieldsParams
        def initialize(field:, params:)
          @field = field
          @params = params
        end

        def call
          section_field_params
        end

        private

        def section_field_params
          return if @params.dig(:state).nil? || !(@field.has_section?)
          return unless selected_option
          dropdown_selected_choice.section_ticket_fields.each_with_object([]) do |ticket_field, mandatory_fields|
            mandatory_fields << ticket_field if mandatory_field?(ticket_field)
          end
        end

        def dropdown_selected_choice
          Helpdesk::PicklistValue.where(id: helpdesk_picklist_value_id, account_id: Account.current.id).first
        end

        def helpdesk_picklist_value_id
          JSON.parse(selected_option[:value])['id']
        end

        def mandatory_field?(field)
          User.current.customer? ? field.required_in_portal : field.required
        end

        def selected_option
          @params.dig(:state, @field.name) && @params.dig(:state, @field.name).values.first['selectedOption']
        end
      end
    end
  end
end

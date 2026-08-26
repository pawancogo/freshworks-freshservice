# frozen_string_literal: true

module Ams
  class TicketService
    class CustomFieldsService < ApplicationService
      attr_reader :custom_fields, :ticket, :workspace_id

      def initialize(ticket:, custom_fields:, workspace_id:)
        @ticket = ticket
        @custom_fields = custom_fields
        @workspace_id = workspace_id
      end

      def call
        slice_custom_fields
        handle_checkbox_fields
        sanitize_fields
        nullify_custom_nested_fields
        handle_dropdown_fields
        assign_custom_fields
        ticket
      end

      private

      def slice_custom_fields
        custom_fields.slice!(*name_mapping.keys)
      end

      def handle_checkbox_fields
        ParamsHelper.assign_checkbox_value(custom_fields, checkbox_names)
      end

      def sanitize_fields
        ParamsHelper.unescape_html_keys_in_request_params_for(picklist_fields, custom_fields)
      end

      def nullify_custom_nested_fields
        nested_field_info = ::Ticket::TicketsValidationHelper.nested_fields(current_context: current_context)
        nested_field_info.each do |nested_field|
          if custom_fields.key?(nested_field[:level1])
            custom_fields[nested_field[:level2]] = nil unless custom_fields.key?(nested_field[:level2])
            custom_fields[nested_field[:level3]] = nil unless nested_field[:level3].nil? || custom_fields.key?(nested_field[:level3])
          elsif custom_fields.key?(nested_field[:level2])
            custom_fields[nested_field[:level3]] = nil unless nested_field[:level3].nil? || custom_fields.key?(nested_field[:level3])
          end
        end
      end

      def handle_dropdown_fields
        custom_fields.each do |field_name, value|
          next unless ticket_dropdown_fields.key?(field_name)

          value = value.to_i
          field_choices = picklist_choices(field_name)
          if field_choices.present? && field_choices.key?(value)
            custom_fields[field_name] = field_choices[value]
          else
            custom_fields.delete(field_name)
          end
        end
      end

      def ticket_dropdown_fields
        @ticket_dropdown_fields ||= current_context.custom_dropdown_fields_from_cache.index_by(&:name)
      end

      def picklist_choices(field_name)
        ticket_dropdown_fields[field_name].ticket_picklist_value_from_cache.each_with_object({}) do |picklist_item, hash|
          hash[picklist_item[:id]] = picklist_item[:value]
        end
      end

      def assign_custom_fields
        return if custom_fields.blank?

        ticket.custom_field = custom_fields
      end

      def current_context
        @current_context ||= Account.current.workspaces_from_cache_by_display_ids.fetch(
          workspace_id,
          Account.current.workspaces_from_cache_by_display_ids[Workspace::PRIMARY_WORKSPACE_DISPLAY_ID]
        )
      end

      # We are obtaining the mapping in order to swap the field names while rendering(both successful and erroneous requests), instead of formatting the fields again.
      def ticket_fields
        @ticket_fields ||= current_context.active_ticket_fields_from_cache.select { |x| !x.field_type.eql?('custom_content') }
      end

      # Should not allow any key value pair inside custom fields hash if no custom fields are available for account.
      def name_mapping
        @name_mapping ||= begin
          name_mapping = ::Ticket::TicketsValidationHelper.name_mapping(ticket_fields) # -> {:text_1 => :text}
          name_mapping.presence || {}
        end
      end

      def picklist_fields
        current_context.all_ticket_custom_fields.each_with_object([]) do |field, arr|
          arr << field.name if ::Ticket::ApiTicketConstants::PICKLIST_FIELD_TYPES.include?(field.field_type)
        end
      end

      def checkbox_names
        ::Ticket::TicketsValidationHelper.custom_checkbox_names(ticket_fields)
      end
    end
  end
end

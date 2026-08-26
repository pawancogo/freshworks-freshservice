# frozen_string_literal: true

module AuditLog
  module Transformers
    module TicketFieldsHelper
      include ::AuditLog::Transformers::EntityNameHelper
      include Itil::LookupMethods

      def get_ticket_field_values(ticket_field, field_value, current_workspace:)
        case
          when %w[default_source default_status default_ticket_type default_urgency default_impact default_priority].include?(ticket_field.field_type)
            get_value_from_choices_hash(ticket_field: ticket_field, field_value: field_value, workspace: current_workspace)
          when ticket_field.field_type == 'default_group'
            get_group_name(safe_to_i(field_value))
          when ticket_field.field_type == 'default_agent'
            get_user_name(field_value.to_i)
          when ticket_field.field_type == 'default_department'
            get_department_name(field_value)
          when ticket_field.all_lookup_field?
            get_value_from_lookup_field(ticket_field, field_value)
          when ticket_field.nested_field? || ticket_field.field_type == 'default_category'
            field_value
          when %w[default_subject default_description].include?(ticket_field.field_type)
            field_value
          when !ticket_field.default?
            custom_ticket_field_value(ticket_field, field_value)
        end
      end  

      # rubocop:disable Metrics/CyclomaticComplexity, Cop/CopDisableFinder
      def translate_ticket_field_value(field)
        case field[:name]
        when 'status'
          I18n.t(Ticket::TicketField::TicketStatus::DEFAULT_STATUSES[safe_to_i(field[:value])]&.downcase)
        when 'priority'
          I18n.t(TicketConstants::PRIORITY_NAMES_BY_KEY[safe_to_i(field[:value])])
        when 'urgency'
          I18n.t(TicketConstants::URGENCY_NAMES_BY_KEY[safe_to_i(field[:value])])
        when 'impact'
          I18n.t(TicketConstants::IMPACT_NAMES_BY_KEY[safe_to_i(field[:value])])
        when 'responder_id'
          get_user_name(safe_to_i(field[:value]))
        when 'add_watcher'
          parse_watchers(field)
        when 'department_id'
          get_department_name(safe_to_i(field[:value]))
        when 'group_id'
          get_group_name(safe_to_i(field[:value]))
        when 'add_task'
          translate_task(field)
        when 'send_email_to_group'
          get_group_name(safe_to_i(field[:email_to]))
        when 'send_email_to_agent'
          get_user_attribute(safe_to_i(field[:email_to]), attribute_name: :email)
        when 'add_comment'
          field[:comment]&.to_s
        else
          field[:value]&.to_s || ''
        end
      end
      def text_field?(field_type)
        %w[custom_text default_planned_effort].include?(field_type)
      end

      def ticket_field_label(field)
        return CustomTranslate.label(field.label) unless field.is_default_field?
        field.get_label_name(field)
      end

      def custom_ticket_field_value(ticket_field, field_value)
        case
        when text_field?(ticket_field.field_type)
          field_value
        when %w[custom_decimal custom_number custom_date custom_paragraph].include?(ticket_field.field_type)
          field_value
        when ticket_field.selectable_fields?
          get_ticket_field_selected_value(ticket_field, field_value)
        when ticket_field.all_lookup_field?
          get_value_from_lookup_field(ticket_field, field_value)
        when ticket_field.field_type == 'custom_checkbox'
          check_box_value(field_value)
        end
      end

      def get_value_from_lookup_field(ticket_field, field_value)
        multi_drop = ticket_field.multi_lookup_field?
        field_value = field_value.split(',') if multi_drop
        values = lookup_field_values(ticket_field, field_value, multi_drop)
        Array.wrap(values).map { |hash| hash[:value] }.join(', ')
      end

      def get_value_from_choices_hash(ticket_field:, field_value:, workspace:)
        choices = ticket_field.choices_hash(true, workspace: workspace)
        choices.fetch(field_value&.to_i, I18n.t("audit_log.jolt_common.description.none"))
      end

      def get_ticket_field_selected_value(ticket_field, field_value)
        selected_value = field_value.split(',')
        choices = ticket_field.picklist_val_choices_hash.transform_keys(&:to_s)
        selected_value.map { |val| choices[val] }.compact.join(', ')
      end

      def check_box_value(field_value)
        if field_value
          I18n.t("js_translations.ticket_table_ui.true")
        else
          I18n.t("js_translations.ticket_table_ui.false")
        end
      end

      private

      def parse_watchers(field)
        if field[:value].is_a?(Array)
          field[:value].map(&:to_i).sort.map { |id| "\"#{get_user_name(id)}\"" }.join(', ')
        else
          "\"#{get_user_name(field[:value].to_i)}\""
        end
      end

      def safe_to_i(value)
        value.to_i if value
      end

      def translate_task(field)
        field[field[:identity].to_sym]
      end
    end
  end
end

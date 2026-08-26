# frozen_string_literal: true

module AuditLog
  module Transformers
    class ScenarioAutomation < AuditLog::Transformers::ModuleTransformer
      include AuditLog::Transformers::TicketFieldsHelper
      include TransformerConstants

      SKIPPED_ACTION_FIELDS = ['set_nested_fields'].freeze

      TICKET_ATTRIBUTE_FIELD_MAPPING = {
        'department_id' => 'department',
        'responder_id' => 'agent',
        'group_id' => 'group'
      }.freeze

      ACTION_ATTRIBUTE_FIELD_MAPPING = {
        'add_tag' => 'add_tags',
        'ticket_type' => 'set_type_as',
        'priority' => 'set_field_label_as',
        'urgency' => 'set_field_label_as',
        'impact' => 'set_field_label_as',
        'status' => 'set_field_label_as',
        'department_id' => 'set_field_label_as',
        'add_comment' => 'add_note',
        'add_watcher' => 'dispatch.add_watcher',
        'add_task' => 'dispatch.add_task',
        'responder_id' => 'ticket.assign_to_agent',
        'send_email_to_agent' => 'send_email_to_agent',
        'send_email_to_requester' => 'send_email_to_requester',
        'send_email_to_group' => 'send_email_to_group',
        'group_id' => 'email_configs.info9',
        'delete_ticket' => 'delete_the_ticket',
        'mark_as_spam' => 'mark_as_spam',
      }.freeze
      def initialize(entry, options = {})
        super
        @module_name = I18n.t("js_translations.audit_logs.transformer.object_type.scenarioautomation", default: @entry[:content][:type])
      end

      def humanize_update(humanized_changes, changes)
        humanized_changes.unshift( Array.wrap(t('updation', { module_name: @module_name, name: @name })) )
        action_data_change = nil

        changes.each do |attribute, state_change|
          attribute = attribute.to_s
          next if attribute == 'custom_fields'

          case attribute
          when 'action_data'
            action_data_change = process_actions_change(state_change)
          else
            next unless should_process?(attribute, state_change)

            previous_val = get_value_or_default(state_change[0])
            new_val = get_value_or_default(state_change[1])
            attribute_name = (attribute == 'label') ? handle_label_attribute : attribute_translation(attribute, {})

            humanized_changes << Array.wrap(t('update', { field: attribute_name, previous_val: previous_val, new_val: new_val}))
          end
        end

        humanized_changes << action_data_change if action_data_change

        humanized_changes
      end

      def humanize_create(humanized_changes)
        description = @entry.dig(:content, :properties, :description)

        humanized_changes << Array.wrap(t('creation', { module_name: @module_name, name: @name }))

        humanized_changes << Array.wrap(attribute_translation('add_description', {description: description})) if description.present?

        action_data = @entry.dig(:content, :changes, :action_data)
        humanized_changes << process_actions_change([{}, action_data.last]) if action_data

        humanized_changes
      end
      def process_actions_change(state_change)
        old_actions = humanize_actions_change(state_change[0])
        new_actions = humanize_actions_change(state_change[1])
        action_changes = []
        action_changes << [old_actions.empty? ? attribute_translation('add_actions') : attribute_translation('modify_actions')]
        old_actions.each do |action, old_value|
          new_value = new_actions[action]
          if new_value.nil?
            action_changes << Array.wrap(attribute_translation('remove_action', { action: get_translated_field_name(action), value: parse_action_value(old_value) }))
          elsif old_value != new_value
            action_changes << Array.wrap(attribute_translation('modify_action', { action: get_translated_field_name(action), old_value: old_value, new_value: new_value }))
          end
        end

        new_actions.each do |action, value|
          action_changes << Array.wrap(attribute_translation('add_action', { action: get_translated_field_name(action), value: parse_action_value(value) })) unless old_actions.key?(action)
        end

        action_changes
      end

      def humanize_actions_change(actions)
        actions.reject { |action| SKIPPED_ACTION_FIELDS.include?(action[:name]) }.each_with_object({}) do |action, result|
          key = action[:name]
          ticket_field = get_ticket_field(key)
          result[key] = action[:field_type]&.start_with?('custom_') ? custom_ticket_field_value(ticket_field, action[:value]) : translate_ticket_field_value(action)
        end
      end

      def get_ticket_field(field_name)
        field_name = field_name.to_s
        normalized_field_name = TICKET_ATTRIBUTE_FIELD_MAPPING[field_name] || field_name
        workspace_ticket_fields[normalized_field_name]
      end
      def get_translated_field_name(field_name)
        if ACTION_ATTRIBUTE_FIELD_MAPPING.key?(field_name)
          return I18n.t(ACTION_ATTRIBUTE_FIELD_MAPPING[field_name], custom_field_name: get_label_for_field(field_name)) if ACTION_ATTRIBUTE_FIELD_MAPPING[field_name] == 'set_field_label_as'
          return I18n.t(ACTION_ATTRIBUTE_FIELD_MAPPING[field_name])
        end

        get_label_for_field(field_name)
      end

      def get_value_or_default(value)
        (value.presence || '-')
      end

      def get_label_for_field(field_name)
        ticket_field = get_ticket_field(field_name)
        case
        when ticket_field.nil?
          I18n.t('audit_log.jolt_common.label.deleted_field')
        when ticket_field.archived_field?
          I18n.t('audit_log.jolt_common.label.archived_field')
        when !ticket_field.default?
          I18n.t('set_field_label_as', custom_field_name: ticket_field.translated_label)
        else
          ticket_field.translated_label
        end
      end

      def workspace_ticket_fields
        @workspace_ticket_fields ||= begin
           workspace = ::Workspace.find_by(display_id: @properties[:workspace_display_id])
           return [] unless workspace
           workspace.ticket_fields_from_cache.index_by do |field|
             field.name
           end
         end
      end

      private

      def parse_action_value(value)
        value.to_s.empty? ? '' : ": \"#{value}\""
      end
    end
  end
end

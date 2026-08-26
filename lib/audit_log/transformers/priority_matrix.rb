# frozen_string_literal: true
module AuditLog
  module Transformers
    class PriorityMatrix < AuditLog::Transformers::ModuleTransformer
      include TransformerConstants

      def initialize(entry, options = {})
        super
        @module_name = I18n.t("js_translations.audit_logs.transformer.object_type.prioritymatrix")
      end

      def humanize_update(humanized_changes, changes)
        (changes || {}).map do |attribute, state_change|
          next unless should_process?(attribute.to_s, state_change)
          human_change = process_change(attribute, state_change)

          if human_change.is_a?(Array) && human_change.length > 1
            humanized_changes.unshift(Array.wrap(t('updation_strong', { module_name: @module_name, name: @name })))
            humanized_changes.push(*human_change)
          else
            humanized_changes.push(Array.wrap(human_change))
          end
        end
        humanized_changes if humanized_changes.length > 1
      end

      private

      def process_change(attribute, state_change)
        case attribute
        when :impact_switch
          process_impact_switch(state_change)
        when :enabled
          process_enabled(state_change)
        when :priority_values
          process_priority_values(state_change)
        else
          nil
        end
      end

      def process_impact_switch(state_change)
        attribute_value = (state_change[1] == true) ? "enabled" : "disabled"
        t('set_attribute', {
          attribute_name: module_level_translation(:impact_switch),
          attribute_val: module_level_translation(attribute_value)
        })
      end

      def process_enabled(state_change)
        attribute_value = (state_change[1] == true) ? "enabled" : "disabled"
        t('set_attribute', {
          attribute_name: module_level_translation(:prioritymatrix),
          attribute_val: module_level_translation(attribute_value)
        })
      end

      def process_priority_values(state_change)
        priority_change_content = process_priority_change(state_change)
        return [] if priority_change_content.empty?

        changes = []
        priority_change_content.each { |content| changes.push(Array.wrap(content)) }
        changes
      end

      def process_priority_change(state_change)
        changed_priority_values = extract_priority_values(state_change)

        changed_priority_values.map do |changed_priority|
          priority_id = changed_priority[0].split("_")

          priority_name1 = I18n.t(TicketConstants::PRIORITY_NAMES_BY_KEY[priority_id[1].to_i]) + " " +
                          I18n.t("audit_log.jolt_common.module.prioritymatrix.label.impact")
          priority_name2 = I18n.t(TicketConstants::PRIORITY_NAMES_BY_KEY[priority_id[0].to_i]) + " " +
                          I18n.t("audit_log.jolt_common.module.prioritymatrix.label.urgency")

          old_label = I18n.t(TicketConstants::PRIORITY_NAMES_BY_KEY[changed_priority[1].to_i])
          new_label = I18n.t(TicketConstants::PRIORITY_NAMES_BY_KEY[changed_priority[2].to_i])

          t('update_fields', { field1: priority_name1, field2: priority_name2, previous_val: old_label, new_val: new_label })
        end
      end

      def extract_priority_values(state_change)
        prev_priority_matrix = JSON.parse(state_change[0])
        new_priority_matrix = JSON.parse(state_change[1])

        changes = []
        prev_priority_matrix.each do |id, val|
          new_priority_matrix.each do |newid, newval|
            changes << [id, val, newval] if id == newid && val != newval
          end
        end
        changes
      end
    end
  end
end

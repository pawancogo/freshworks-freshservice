# frozen_string_literal: true

module AuditLog
  module Transformers
    module ServiceHealthMonitoring
      # Transforms Service Health Status audit log entries into human-readable strings.
      #
      # ## Input payload expectations
      # This transformer is driven by `content.changes` (exposed via `model_changes` in `BaseCore::ServiceBaseTransformer`).
      #
      # Supported change keys:
      # - `label`: `[old, new]`
      # - `enabled`: `[old, new]` where values can be boolean, numeric, or "true"/"false" strings
      # - `rules_added`: `[rule_hash, ...]`
      # - `rules_removed`: `[rule_hash, ...]`
      # - `rules_modified`: list of either:
      #   - `[old_rule_hash, new_rule_hash]` pairs, or
      #   - `{ old_rule: old_rule_hash, new_rule: new_rule_hash }` hashes
      # - `operator_changes`: list where the new operator is typically found at `[0][1][:operator]`
      #
      # ## Rule/value formatting
      # A rule is a hash with keys like `module`, `property`, `operator`, and `value`/`values`.
      # `value`/`values` may be:
      # - scalar (string/number/bool)
      # - array of scalars/hashes
      # - hash (uses its `label`)
      class ServiceHealthStatusTransformer < BaseCore::ServiceBaseTransformer
        def transform_description
          reset_run_state!
          humanized_changes = super
          add_rules_conditions_message(humanized_changes)
          add_title(humanized_changes)
          humanized_changes
        ensure
          clear_run_state!
        end

        private

        def t(key, options = {})
          I18n.t("audit_log.service_health_monitoring.description.service_health_status.#{key}", **options)
        end

        def reset_run_state!
          @new_label = nil
          @rules_added = []
          @rules_modified = []
          @rules_removed = []
          @operator_changed = []
        end

        def clear_run_state!
          @new_label = nil
          @rules_added = nil
          @rules_modified = nil
          @rules_removed = nil
          @operator_changed = nil
        end

        def label_update(humanized_changes, state_change)
          old_label, new_label = Array.wrap(state_change)
          return if old_label.blank? || new_label.blank?
          return if old_label.to_s == new_label.to_s
          @new_label = new_label
          humanized_changes << t("label_update", old_name: old_label, new_name: new_label)
        end

        def enabled_update(humanized_changes, state_change)
          old_enabled, new_enabled = Array.wrap(state_change)
          old_val = truthy?(old_enabled)
          new_val = truthy?(new_enabled)
          return if old_val == new_val

          status = new_val ? t("enabled") : t("disabled")
          new_label_from_changes = Array.wrap(model_changes[:label])[1]
          display_name = @new_label.presence || new_label_from_changes.presence || service_health_status_name

          humanized_changes << t("enabled_update", name: display_name, status: status)
        end

        def rules_added(state_change)
          @rules_added.concat(Array.wrap(state_change))
        end

        def rules_removed(state_change)
          @rules_removed.concat(Array.wrap(state_change))
        end

        # `rules_modified` supports two payload shapes:
        # - `[old_rule_hash, new_rule_hash]`
        # - `{ old_rule: old_rule_hash, new_rule: new_rule_hash }`
        def rules_modified(state_change)
          Array.wrap(state_change).each do |rule_change|
            old_rule, new_rule = extract_rule_pair(rule_change)
            @rules_removed << old_rule if old_rule.present?
            @rules_added << new_rule if new_rule.present?
          end
        end

        def operator_changed(state_change)
          @operator_changed = Array.wrap(state_change)
        end

        def add_rules_conditions_message(humanized_changes)
          load_rules_changes_from_payload!

          added_rules = format_rules_list(@rules_added)
          removed_rules = format_rules_list(@rules_removed)

          op_string = operator_change_string
          return if added_rules.blank? && removed_rules.blank? && op_string.blank?

          humanized_changes << t('operator_update', operation: op_string) if op_string.present?
          Array.wrap(added_rules).each do |rule|
            humanized_changes << t('conditions_update_added_title', added: rule)
          end

          Array.wrap(removed_rules).each do |rule|
            humanized_changes << t('conditions_update_removed_title', removed: rule)
          end
        end

        def service_health_status_name
          model_properties[:label].presence.to_s
        end

        def add_title(humanized_changes)
          return if humanized_changes.blank?

          agent_name = @entry.dig(:actor, :name).presence ||
            model_properties.dig(:actor, :name).presence ||
            'System'

          if humanized_changes.size == 1
            humanized_changes[0] = "#{t('singular_prefix', agent: agent_name)} #{humanized_changes[0]}"
          else
            title_name = @new_label.presence || service_health_status_name
            humanized_changes.unshift(t('update', agent: agent_name, name: title_name))
          end
        end

        def format_rules_list(rules)
          Array.wrap(rules).filter_map { |rule| format_rule(rule) }.uniq
        end

        def format_rule(rule)
          return unless rule.is_a?(Hash)

          r = rule.deep_symbolize_keys
          mod = humanize_identifier(r[:module])
          prop = humanize_identifier(r[:property])
          op = r[:operator].to_s
          return if mod.blank? || prop.blank? || op.blank?

          value_str = format_value(r.key?(:value) ? r[:value] : r[:values])
          return if value_str.blank?

          "#{mod}.#{prop} #{op} #{value_str}"
        end

        # Converts identifiers like "service_status" into "Service Status".
        def humanize_identifier(value)
          case value
          when Hash
            # Some payloads send a "display object" for fields, e.g.
            # { "name": "impact", "label": "Impact" }
            display = value[:label]
            return if display.blank?
            humanize_identifier(display)
          else
            value&.titleize
          end
        end

        # Formats the right-hand side of a rule.
        #
        # - Arrays are flattened recursively and joined with ", "
        # - Hash values use their `label` (symbol or string key)
        # - Scalars are titleized
        def format_value(val)
          case val
          when Array
            val.map { |v| format_value(v) }.reject(&:blank?).join(', ')
          when Hash
            label = val[:label]
            return if label.blank?
            format_value(label)
          when NilClass
            nil
          else
            val.to_s.tr('_', ' ').titleize
          end
        end

        def load_rules_changes_from_payload!
          rules_added(model_properties[:rules_added])
          rules_removed(model_properties[:rules_removed])
          rules_modified(model_properties[:rules_modified])
          operator_changed(model_properties[:operator_changes])
        end

        # Returns "ALL"/"ANY" if `operator_changes` is present and contains a new operator.
        def operator_change_string
          return if @operator_changed.blank?

          operator = @operator_changed.dig(0, 1, :operator) ||
            @operator_changed.dig(0, 1, 'operator') ||
            @operator_changed.dig(0, 1)

          return if operator.blank?

          (operator.to_s == 'and') ? 'ALL' : 'ANY'
        end

        def extract_rule_pair(rule_change)
          case rule_change
          when Array
            rule_change
          when Hash
            h = rule_change.deep_symbolize_keys
            [h[:old_rule], h[:new_rule]]
          else
            [nil, nil]
          end
        end

        def truthy?(val)
          return val if val == true || val == false
          return val.to_i != 0 if val.is_a?(Numeric)

          if val.is_a?(String)
            v = val.strip.downcase
            return true if v == 'true'
            return false if v == 'false'
          end

          !!val
        end
      end
    end
  end
end

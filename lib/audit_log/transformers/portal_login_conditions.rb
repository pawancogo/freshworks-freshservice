# frozen_string_literal: true

module AuditLog
  module Transformers
    module PortalLoginConditions
      I18N_LOGIN_CONDITION_FIELDS = 'audit_log.portal.login_condition_fields'.freeze
      I18N_LOGIN_OPERATORS = 'audit_log.portal.login_operators'.freeze
      I18N_LOGIN_CONDITION_VALUES = 'audit_log.portal.login_condition_values'.freeze
      I18N_LOGIN_TYPE = 'audit_log.portal.login_type'.freeze
      # Unit separator: stable join for array values in fingerprints (avoids ambiguity vs comma inside values).
      PORTAL_LOGIN_CONDITION_ARRAY_FP_JOINER = "\u001f".freeze

      private

      def process_login_config_change(humanized_changes, state_change)
        old_config = normalize_portal_login_config_snapshot(state_change[0])
        new_config = normalize_portal_login_config_snapshot(state_change[1])

        old_type_name = get_login_type_name(old_config[:login_type])
        new_type_name = get_login_type_name(new_config[:login_type])
        if old_type_name != new_type_name
          humanized_changes << Array.wrap(t('update', {
            field: I18n.t("#{self.class::PORTAL_I18N_ATTRIBUTES}.login_config"),
            previous_val: old_type_name,
            new_val: new_type_name
          }))
        end

        append_portal_login_conditions_audit_lines(
          humanized_changes,
          old_config[:login_configs],
          new_config[:login_configs]
        )
      end

      def normalize_portal_login_config_snapshot(raw)
        h = coerce_to_indifferent_hash(raw&.presence)
        {
          login_type: h[:login_type],
          login_configs: coerce_to_indifferent_hash(h[:login_configs]&.presence) # null or {}
        }
      end

      def flatten_portal_login_conditions(configs)
        root = coerce_to_indifferent_hash(configs.presence)
        return [] if root.blank?

        %w[all any].flat_map { |key| (root[key] || []).flat_map { |node| collect_portal_login_condition_nodes(node) } }
      end

      def collect_portal_login_condition_nodes(node)
        return [] if node.blank?
        return [coerce_to_indifferent_hash(node)] if leaf_portal_login_condition?(node)

        nested = coerce_to_indifferent_hash(node)
        %w[all any].flat_map { |key| (nested[key] || []).flat_map { |child| collect_portal_login_condition_nodes(child) } }
      end

      def leaf_portal_login_condition?(node)
        coerce_to_indifferent_hash(node)[:name].present?
      end

      def portal_login_condition_leaf_multiset(leaves)
        leaves.map { portal_login_condition_signature(_1) }.sort
      end

      def portal_login_condition_signature(condition)
        c = coerce_to_indifferent_hash(condition)
        name = c[:name]
        op = c[:operator]
        val = portal_login_condition_value_fingerprint(c[:value])
        "#{name}|#{op}|#{val}"
      end

      # values can be array, nil, or anything else, so we need to handle all cases
      def portal_login_condition_value_fingerprint(value)
        case value
        when Array
          value.map(&:to_s).sort.join(PORTAL_LOGIN_CONDITION_ARRAY_FP_JOINER)
        when nil
          ''
        else
          value.to_s
        end
      end

      def same_portal_login_field_and_operator?(left_condition, right_condition)
        left = coerce_to_indifferent_hash(left_condition)
        right = coerce_to_indifferent_hash(right_condition)
        left[:name] == right[:name] && left[:operator] == right[:operator]
      end

      # Removes matching unchanged leaves from both sides (same portal_login_condition_signature).
      # Return value is [old_only, new_only]; extract_portal_login_condition_modifications then finds value updates.
      def partition_portal_login_condition_changes(old_leaves, new_leaves)
        old_work = old_leaves.dup
        new_work = new_leaves.dup
        new_work.reject! do |c|
          idx = old_work.find_index { |oc| portal_login_condition_signature(oc) == portal_login_condition_signature(c) }
          if idx
            old_work.delete_at(idx)
            true
          else
            false
          end
        end
        [old_work, new_work]
      end

      def extract_portal_login_condition_modifications(removed, added)
        mods = []
        removed = removed.dup
        added = added.dup
        removed.dup.each do |r|
          idx = added.find_index do |a|
            same_portal_login_field_and_operator?(r, a) &&
              portal_login_condition_signature(r) != portal_login_condition_signature(a)
          end
          next unless idx

          mods << [r, added[idx]]
          removed.delete(r)
          added.delete_at(idx)
        end
        [mods, removed, added]
      end

      def append_portal_login_conditions_audit_lines(humanized_changes, old_configs, new_configs)
        old_leaves = flatten_portal_login_conditions(old_configs)
        new_leaves = flatten_portal_login_conditions(new_configs)
        return if portal_login_condition_leaf_multiset(old_leaves) == portal_login_condition_leaf_multiset(new_leaves)

        removed, added = partition_portal_login_condition_changes(old_leaves, new_leaves)
        mods, removed, added = extract_portal_login_condition_modifications(removed, added)

        mods.each do |old_c, new_c|
          humanized_changes << Array.wrap(t('portal_login_condition_modified', {
            previous_val: format_portal_login_condition_line(old_c),
            new_val: format_portal_login_condition_line(new_c)
          }))
        end

        removed.each do |c|
          humanized_changes << Array.wrap(t('portal_login_condition_removed', {
            condition: format_portal_login_condition_line(c)
          }))
        end

        added.each do |c|
          humanized_changes << Array.wrap(t('portal_login_condition_added', {
            condition: format_portal_login_condition_line(c)
          }))
        end
      end

      def format_portal_login_condition_line(condition)
        c = coerce_to_indifferent_hash(condition)
        field_label = portal_field_label_i18n_or_humanize(I18N_LOGIN_CONDITION_FIELDS, c[:name])
        op = c[:operator]
        return "#{field_label} #{portal_login_operator_phrase(op)}".strip if %w[is_empty is_not_empty].include?(op)

        field_key = c[:name]
        "#{field_label} #{portal_login_operator_phrase(op)} #{format_portal_login_condition_value(c[:value], field_key, op)}".strip
      end

      def portal_login_operator_phrase(operator)
        tk = "#{I18N_LOGIN_OPERATORS}.#{operator}"
        I18n.t(tk, default: operator.tr('_', ' '))
      end

      def format_portal_login_condition_value(value, field_name = nil, operator = nil)
        formatted = format_vip_or_helpdesk_login_value(value, field_name, operator)
        return formatted if formatted.present?

        return format_portal_login_language_values(value) if field_name.to_s == 'language'

        return TransformerConstants::NONE if value.nil?

        if field_name.present? && ::Portal::LoginConfigTransformer::LOOKUP_FIELDS.include?(field_name)
          display = resolve_portal_login_condition_lookup_display(field_name, value)
          return display if display.present?
        end

        return format_portal_login_array_value(value) if value.is_a?(Array)

        value
      end

      def format_vip_or_helpdesk_login_value(value, field_name, operator)
        case field_name
        when 'vip_user'
          format_portal_vip_user_condition_display(operator).presence
        when 'helpdesk_agent'
          format_portal_helpdesk_agent_condition_display(value).presence
        end
      end

      def format_portal_login_array_value(value)
        value.empty? ? TransformerConstants::NONE : value.join(', ')
      end

      def format_portal_vip_user_condition_display(operator)
        case operator
        when 'selected'
          I18n.t("#{I18N_LOGIN_CONDITION_VALUES}.selected")
        when 'not_selected'
          I18n.t("#{I18N_LOGIN_CONDITION_VALUES}.not_selected")
        end
      end

      def format_portal_helpdesk_agent_condition_display(value)
        case value
        when 'true'
          I18n.t("#{I18N_LOGIN_CONDITION_VALUES}.helpdesk_agent_agent")
        when 'false'
          I18n.t("#{I18N_LOGIN_CONDITION_VALUES}.helpdesk_agent_requester")
        end
      end

      # Hypertrail sends an array of locale codes (e.g. +%w[hr ar ca cs]+) for +language+ conditions.
      def format_portal_login_language_values(value)
        lang_codes = value.is_a?(Array) ? value : [value]
        return TransformerConstants::NONE if lang_codes.empty?
        lang_codes.map { |lc| get_language_name(lc) }.join(', ')
      end

      def resolve_portal_login_condition_lookup_display(field_name, value)
        return nil if value.blank?

        account = ::Account.current
        records_by_id = case field_name # id => #<record ...>
        when 'reporting_manager_id'
          account.all_users.where(id: value).index_by(&:id)
        when 'department_ids'
          account.departments.where(id: value).index_by(&:id)
        when 'location_id'
          account.cmdb_locations.where(id: value).index_by(&:id)
        else
          {}
        end

        value.map { |id| records_by_id[id]&.name.presence || id }.join(', ')
      rescue StandardError
        value.map(&:to_s).join(', ')
      end

      def get_login_type_name(login_type)
        return TransformerConstants::NONE if login_type.blank?
        case login_type
        when 'all'
          I18n.t("#{I18N_LOGIN_TYPE}.all_users")
        when 'specific'
          I18n.t("#{I18N_LOGIN_TYPE}.specific_users")
        else
          login_type.humanize
        end
      end
    end
  end
end

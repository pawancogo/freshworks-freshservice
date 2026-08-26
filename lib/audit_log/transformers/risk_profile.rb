# frozen_string_literal: true
require 'risk_profiles/public/constants'

module AuditLog
  module Transformers
    class RiskProfile < AuditLog::Transformers::ModuleTransformer
      include AuditLog::Transformers::BaseLevelAgreement

      DATE_RANGE_OPERATORS = {
        is_in_the_range: 'between',
        bt: 'between'
      }.freeze

      def humanize_create(humanized_changes)
        super
        append_create_detail_lines(humanized_changes)
      end

      def humanize_destroy(humanized_changes)
        super
      end

      def humanize_update(humanized_changes, changes)
        humanized_changes << Array.wrap(t('updation', { module_name: @module_name, name: @name }))

        changes = normalize_change_values(changes)

        title_change = changes.dig(:name)
        humanized_changes << Array.wrap(
          t('update', field: module_level_translation('title'), previous_val: title_change[0].to_s, new_val: title_change[1].to_s)
        ) if title_change.present?

        description_change = changes.dig(:description)
        if description_change.present?
          description_change[0].present? ? humanized_changes << Array.wrap(
            t('update', field: module_level_translation('description'), previous_val: description_change[0].to_s, new_val: description_change[1].to_s)
          ) : set_description(humanized_changes, description_change[1])
        end

        config_change = changes.dig(:config)
        append_updated_config_changes(humanized_changes, config_change) if config_change.present?
        score_conditions_change = changes.dig(:score_conditions)
        append_updated_score_conditions_changes(humanized_changes, score_conditions_change) if score_conditions_change.present?

        status_change = changes.dig(:status)
        humanized_changes << Array.wrap(
          t('set_profile_status', { status: status_change[1].to_s.humanize })
        ) if status_change.present?

      end

      def append_updated_score_conditions_changes(humanized_changes, score_conditions_change)
        old_field_conditions = score_conditions_change[0].dig(:field_conditions)
        new_field_conditions = score_conditions_change[1].dig(:field_conditions)
        newly_added_score_params_keys = new_field_conditions.keys - old_field_conditions.keys
        deleted_score_params_keys = old_field_conditions.keys - new_field_conditions.keys
        updated_score_params_keys = new_field_conditions.keys & old_field_conditions.keys
        newly_added_score_params_keys.each do |field_name|
          condition_lines_for_added_parameters = add_score_conditions_parameters(field_name, new_field_conditions[field_name])
          humanized_changes << Array.wrap([t('added_scoring_rules_for_parameter', parameter_name: translated_label(field_name)), *condition_lines_for_added_parameters].join('<br>'))
        end
        updated_score_params_keys.each do |field_name|
          add_updated_score_conditions_parameters(field_name, old_field_conditions[field_name], new_field_conditions[field_name], humanized_changes)
        end
        deleted_score_params_keys.each do |field_name|
          humanized_changes << Array.wrap(t('removed_scoring_rules_for_parameter', parameter_name: translated_label(field_name)))
        end
      end

      def add_updated_score_conditions_parameters(field_name, old_field_conditions, new_field_conditions, humanized_changes)
        old_condition_groups = old_field_conditions.dig(:condition_groups)
        new_condition_groups = new_field_conditions.dig(:condition_groups)
        old_condition_group_value_hash = condition_group_operator_score_hash(old_condition_groups)
        new_condition_group_value_hash = condition_group_operator_score_hash(new_condition_groups)
        new_added_conditions_for_field = new_condition_group_value_hash.keys - old_condition_group_value_hash.keys
        new_removed_conditions_for_field = old_condition_group_value_hash.keys - new_condition_group_value_hash.keys
        # Common conditions should be marked "updated" only when score changed.
        new_modified_conditions_for_field = (new_condition_group_value_hash.keys & old_condition_group_value_hash.keys).select do |parameter|
          old_condition_group_value_hash[parameter] != new_condition_group_value_hash[parameter]
        end
        condition_lines_for_added_parameters, condition_lines_for_removed_parameters, condition_lines_for_common_parameters, modified_score_conditions_lines = [], [], [], []
        new_added_conditions_for_field.each do |parameter|
          condition_lines_for_added_parameters << t('added_scoring_condition_when', { field: translated_label(field_name), operator: get_translated_operator(parameter[0]), value: parameter[1].to_s.humanize, score: new_condition_group_value_hash[parameter].to_s })
        end
        new_removed_conditions_for_field.each do |parameter|
          condition_lines_for_removed_parameters << t('removed_scoring_condition_when', { field: translated_label(field_name), operator: get_translated_operator(parameter[0]), value: parameter[1].to_s.humanize, score: old_condition_group_value_hash[parameter].to_s })
        end
        new_modified_conditions_for_field.each do |parameter|
          translated_operator = get_translated_operator(parameter[0])
          condition_lines_for_common_parameters << t('updated_scoring_condition_when', {
            field: translated_label(field_name),
            old_operator: translated_operator,
            old_value: parameter[1].to_s.humanize,
            old_score: old_condition_group_value_hash[parameter].to_s,
            new_operator: translated_operator, new_value: parameter[1].to_s.humanize, new_score: new_condition_group_value_hash[parameter].to_s
          })
        end

        modified_score_conditions_lines += Array.wrap([t('updated_scoring_rules_for_parameter', parameter_name: translated_label(field_name)), *condition_lines_for_common_parameters]) if condition_lines_for_common_parameters.present?
        modified_score_conditions_lines += Array.wrap([t('removed_scoring_rules_for_parameter', parameter_name: translated_label(field_name)), *condition_lines_for_removed_parameters]) if condition_lines_for_removed_parameters.present?
        modified_score_conditions_lines += Array.wrap([t('added_scoring_rules_for_parameter', parameter_name: translated_label(field_name)), *condition_lines_for_added_parameters]) if condition_lines_for_added_parameters.present?
        humanized_changes << Array.wrap(modified_score_conditions_lines.join('<br>')) if modified_score_conditions_lines.present?
      end

      def append_updated_config_changes(humanized_changes, config_change)
        old_config = config_change[0]
        new_config = config_change[1]
        if old_config[:type] != new_config[:type]
          manual_weights?(new_config) ? humanized_changes << Array.wrap(t('enabled_attribute', { attribute_name: module_level_translation('assign_weights') })) :
            humanized_changes << Array.wrap(t('disabled_attribute', { attribute_name: module_level_translation('assign_weights') }))
        end
        append_updated_weightage_distribution_changes(humanized_changes, config_change) if manual_weights?(new_config)
      end

      def append_updated_weightage_distribution_changes(humanized_changes, config_change)
        old_weightage_distribution = config_change[0][:weightage_distribution] || {}
        new_weightage_distribution = config_change[1][:weightage_distribution] || {}
        condition_lines_for_added_parameters, condition_lines_for_removed_parameters, condition_lines_for_common_parameters = [], [], []
        added_parameters = new_weightage_distribution.keys - old_weightage_distribution.keys
        removed_paramers = old_weightage_distribution.keys - new_weightage_distribution.keys
        common_parameters = new_weightage_distribution.keys & old_weightage_distribution.keys
        added_parameters.each do |parameter|
          condition_lines_for_added_parameters << t('added_field_with_weight', { field_key: translated_label(parameter), weight: new_weightage_distribution[parameter].to_s })
        end
        removed_paramers.each do |parameter|
          condition_lines_for_removed_parameters << t('removed_field_with_weight', { field_key: translated_label(parameter), weight: old_weightage_distribution[parameter].to_s })
        end
        common_parameters.each do |parameter|
          condition_lines_for_common_parameters << t('updated_field_with_weight', { field_key: translated_label(parameter), previous_val: old_weightage_distribution[parameter].to_s, new_val: new_weightage_distribution[parameter].to_s }) if old_weightage_distribution[parameter] != new_weightage_distribution[parameter]
        end
        combined_condition_changes = [*condition_lines_for_added_parameters, *condition_lines_for_common_parameters, *condition_lines_for_removed_parameters]
        humanized_changes << Array.wrap(combined_condition_changes.join('<br>')) if combined_condition_changes.present?
      end

      private

      def condition_group_operator_score_hash(condition_groups)
        condition_groups.flat_map do |entry|
          entry[:conditions].map do |c|
            [[c[:operator], get_display_name_for_entry(c)], entry[:score]]
          end
        end.to_h
      end

      def append_create_detail_lines(humanized_changes)
        model_changes = get_creation_model_changes

        description = model_changes.dig(:description)
        set_description(humanized_changes, description) if description.present?

        config = model_changes.dig(:config)
        manual_weights?(config) ? append_weightage_distribution_detail_lines(humanized_changes, model_changes) :
          humanized_changes << Array.wrap(t('disabled_attribute', { attribute_name: module_level_translation('assign_weights') }))

        append_score_condition_detail_lines(humanized_changes, model_changes)
        humanized_changes << Array.wrap(t('set_profile_status', { status: model_changes.dig(:status).to_s.humanize }))
      end

      def append_weightage_distribution_detail_lines(humanized_changes, model_changes)
        weightage_distribution = model_changes.dig(:config, :weightage_distribution) || {}
        weightage_distribution_lines = []
        weightage_distribution.each do |field_key, weight|
          weightage_distribution_lines << t('added_field_with_weight', { field_key: translated_label(field_key), weight: weight.to_s })
        end
        combined_weightage_distribution_text = [t('enabled_attribute', attribute_name: module_level_translation('assign_weights')),
                                               *weightage_distribution_lines].join('<br>')

        humanized_changes << Array.wrap(combined_weightage_distribution_text)
      end

      def append_score_condition_detail_lines(humanized_changes, model_changes)
        field_conditions = model_changes.dig(:score_conditions, :field_conditions) || {}
        field_conditions.each do |field_name, condition_groups|
          condition_lines = add_score_conditions_parameters(field_name, condition_groups)
          next if condition_lines.empty?
          combined_scoring_text = [
            t('added_scoring_rules_for_parameter', parameter_name: translated_label(field_name)),
            *condition_lines
          ].join('<br>')
          humanized_changes << Array.wrap(combined_scoring_text)
        end
      end

      def add_score_conditions_parameters(field_name, condition_groups)
        condition_lines = []
        condition_groups.dig(:condition_groups).each do |each_group|
          score = each_group[:score].present? ? each_group[:score].to_s : TransformerConstants::NONE
          each_group[:conditions].each do |condition|
            field, operator, value = translated_label(condition[:name]), get_translated_operator(condition[:operator]), get_display_name_for_entry(condition)
            condition_lines << t('added_scoring_condition_when', { field: field, operator: operator, value: value, score: score })
          end
        end
        condition_lines
      end

      def normalize_change_values(changes)
        return changes if changes.blank?
        changes.each do |key, value|
          next unless ::RiskProfiles::Public::Constants::SERIALIZED_JSON_FIELDS.include?(key.to_sym)
          value[0] = json_parse_value(value[0]) if value[0].present?
          value[1] = json_parse_value(value[1]) if value[1].present?
        end
        changes
      end

      def json_parse_value(value)
        parsed = value.is_a?(String) ? JSON.parse(value) : value
        parsed.deep_symbolize_keys
      rescue JSON::ParserError
        value
      end

      def get_creation_model_changes
        changes = @entry.dig(:content, :changes) || {}
        changes = normalize_change_values(changes)
        model_changes = Hash.new
        changes.each do |key, value|
          model_changes[key] = value[1]
        end
        model_changes
      end

      def set_description(humanized_changes, description)
        humanized_changes << Array.wrap(t('set_attribute_as_bold', { attribute_name: module_level_translation('description'), attribute_val: description.to_s }))
      end

      def get_display_name_for_entry(entry)
        display_key = (entry.key?(:label) && entry[:label].present?) ? :label : :value
        display_name = entry[display_key].is_a?(Array) ? entry[display_key].join(', ') : entry[display_key].to_s
        display_name
      end

      def get_translated_operator(operator_key)
        return '' if operator_key.blank?

        operator_sym = operator_key.to_sym
        if (va_operator = Va::Constants.operator_list[operator_sym])
          va_operator.downcase
        elsif (date_range_operator = DATE_RANGE_OPERATORS[operator_sym])
          I18n.t("audit_log.jolt_common.module.risk_profile.operators.#{date_range_operator}")
        else
          operator_key.to_s.humanize.downcase
        end
      end

      def manual_weights?(config)
        config[:type] == ::RiskProfiles::Public::Constants::CONFIG_TYPE[:manual_weights]
      end

      def account
        @account ||= ::Account.current
      end

      def translated_label(key)
        return '' if key.blank?

        key_sym = key.to_sym
        return get_translation_keys[key_sym] if get_translation_keys.key?(key_sym)

        key_str = key.to_s
        custom_field = risk_profile_custom_field_for(key_str)
        return custom_field.label if custom_field
        planning_field = risk_profile_planning_field_for(key_str)
        return planning_field.label if planning_field
        nested_field = risk_profile_nested_field_for(key_str)
        return nested_field.label if nested_field
        key_str.humanize
      end

      def risk_profile_custom_field_for(key)
        ff_col = key.starts_with?(Import::CustomField::GLOBAL_COMMON_PREFIX) ||
                 key.starts_with?(Itil::ChangeField::MSCF_COL_PREFIX) ||
                 key.starts_with?(Itil::ChangeField::LF_VIR_COL_PREFIX)
        col = ff_col ? :prefered_ff_col : :name
        account.change_fields_from_cache.detect { |f| f.safe_send(col) == key }
      end

      def risk_profile_nested_field_for(key)
        account.change_nested_fields_from_cache
               .map(&:nested_fields).flatten
               .detect { |f| f.name == key }
      end

      def risk_profile_planning_field_for(key)
        account.change_planning_fields_from_cache.detect { |f| f.name == key }
      end
    end
  end
end

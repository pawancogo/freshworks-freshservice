# frozen_string_literal: true

require 'policy/constants'

RISK_COMPUTATION_METHOD = {
  highest_severity: 1,
  weighted_average: 2
}.freeze

module AuditLog
  module Transformers
    class RiskPolicy < AuditLog::Transformers::ModuleTransformer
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
        changes = normalize_change_values(changes)
        humanized_changes << Array.wrap(t('updation', { module_name: @module_name, name: @name }))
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

        condition_data = changes.dig(:condition_data)
        add_updated_condition_data_for_policy(humanized_changes, condition_data) if condition_data.present?

        action_data = changes.dig(:action_data)
        add_updated_action_data_for_policy(humanized_changes, action_data) if action_data.present?

        position_change = changes.dig(:position)
        humanized_changes << Array.wrap(
          t('updated_risk_policy_position', old_value: position_change[0].to_s, new_value: position_change[1].to_s)
        ) if position_change.present?

        status_change = changes.dig(:status)
        humanized_changes << Array.wrap(
          t('updated_risk_policy_status', old_value: humanize_status(status_change[0]), new_value: humanize_status(status_change[1]))
        ) if status_change.present?

        active_change = changes.dig(:active)
        humanized_changes << Array.wrap(
          t('updated_risk_policy_active', old_value: humanize_active(active_change[0]), new_value: humanize_active(active_change[1]))
        ) if active_change.present?
      end

      private

      def account
        @account ||= ::Account.current
      end

      def add_updated_action_data_for_policy(humanized_changes, action_data)
        add_updated_weightable_distribution_for_policy(humanized_changes, action_data)
        add_updated_risk_profile_for_policy(humanized_changes, action_data)
        add_updated_survey_for_policy(humanized_changes, action_data)
      end

      def add_updated_risk_profile_for_policy(humanized_changes, action_data)
        old_action_data, new_action_data = action_data[0], action_data[1]
        old_risk_profile = old_action_data.dig(:risk_assessment_sources, :risk_profile)
        new_risk_profile = new_action_data.dig(:risk_assessment_sources, :risk_profile)
        append_risk_profile_enabled_toggle_lines(humanized_changes, old_risk_profile, new_risk_profile)
        append_risk_profile_selection_change_lines(humanized_changes, old_risk_profile, new_risk_profile)
        append_risk_profile_weight_lines(humanized_changes, old_risk_profile, new_risk_profile, new_action_data)
      end

      def append_risk_profile_enabled_toggle_lines(humanized_changes, old_risk_profile, new_risk_profile)
        return if old_risk_profile.dig(:enabled) == new_risk_profile.dig(:enabled)

        if new_risk_profile.dig(:enabled)
          humanized_changes << Array.wrap(t('enable_risk_profile_for_policy', { risk_profile_name: get_display_name_for_entry(new_risk_profile) }))
        else
          humanized_changes << Array.wrap(t('disable_risk_profile_for_policy', { risk_profile_name: get_display_name_for_entry(old_risk_profile) }))
        end
      end

      def append_risk_profile_selection_change_lines(humanized_changes, old_risk_profile, new_risk_profile)
        if !old_risk_profile.dig(:id) && new_risk_profile.dig(:id).present?
          humanized_changes << Array.wrap(t('added_risk_profile_for_policy', { risk_profile_name: get_display_name_for_entry(new_risk_profile) }))
        elsif old_risk_profile.dig(:id).present? && new_risk_profile.dig(:id).blank?
          humanized_changes << Array.wrap(t('removed_risk_profile_for_policy', { risk_profile_name: get_display_name_for_entry(old_risk_profile) }))
        elsif old_risk_profile.dig(:id) != new_risk_profile.dig(:id)
          humanized_changes << Array.wrap(t('updated_risk_profile_for_policy', {
            old_risk_profile_name: get_display_name_for_entry(old_risk_profile), new_risk_profile_name: get_display_name_for_entry(new_risk_profile)
          }))
        end
      end

      def append_risk_profile_weight_lines(humanized_changes, old_risk_profile, new_risk_profile, new_action_data)
        return unless risk_computation_method(new_action_data) == :weighted_average && old_risk_profile.dig(:weight) != new_risk_profile.dig(:weight)

        humanized_changes << Array.wrap(t('updated_risk_profile_weight_distribution', {
          old_risk_profile_weight_distribution: old_risk_profile.dig(:weight).to_s,
          new_risk_profile_weight_distribution: new_risk_profile.dig(:weight).to_s
        }))
      end

      def add_updated_survey_for_policy(humanized_changes, action_data)
        old_action_data, new_action_data = action_data[0], action_data[1]
        old_survey = old_action_data.dig(:risk_assessment_sources, :survey)
        new_survey = new_action_data.dig(:risk_assessment_sources, :survey)
        append_survey_enabled_toggle_lines(humanized_changes, old_survey, new_survey)
        append_survey_selection_change_lines(humanized_changes, old_survey, new_survey)
        append_survey_weight_lines(humanized_changes, old_survey, new_survey, new_action_data)
      end

      def append_survey_enabled_toggle_lines(humanized_changes, old_survey, new_survey)
        return if old_survey.dig(:enabled) == new_survey.dig(:enabled)

        if new_survey.dig(:enabled)
          humanized_changes << Array.wrap(t('enable_survey_for_policy', { survey_name: get_display_name_for_entry(new_survey) }))
        else
          humanized_changes << Array.wrap(t('disable_survey_for_policy', { survey_name: get_display_name_for_entry(old_survey) }))
        end
      end

      def append_survey_selection_change_lines(humanized_changes, old_survey, new_survey)
        if !old_survey.dig(:id) && new_survey.dig(:id).present?
          humanized_changes << Array.wrap(t('added_survey_for_policy', { survey_name: get_display_name_for_entry(new_survey) }))
        elsif old_survey.dig(:id).present? && new_survey.dig(:id).blank?
          humanized_changes << Array.wrap(t('removed_survey_for_policy', { survey_name: get_display_name_for_entry(old_survey) }))
        elsif old_survey.dig(:id) != new_survey.dig(:id)
          humanized_changes << Array.wrap(t('updated_survey_for_policy', {
            old_survey_name: get_display_name_for_entry(old_survey), new_survey_name: get_display_name_for_entry(new_survey)
          }))
        end
      end

      def append_survey_weight_lines(humanized_changes, old_survey, new_survey, new_action_data)
        return unless risk_computation_method(new_action_data) == :weighted_average && old_survey.dig(:weight) != new_survey.dig(:weight)

        humanized_changes << Array.wrap(t('updated_survey_weight_distribution', {
          old_survey_weight_distribution: old_survey.dig(:weight).to_s,
          new_survey_weight_distribution: new_survey.dig(:weight).to_s
        }))
      end

      def add_updated_weightable_distribution_for_policy(humanized_changes, action_data)
        old_action_data, new_action_data = action_data[0], action_data[1]
        return if risk_computation_method(old_action_data) == risk_computation_method(new_action_data)

        humanized_changes << Array.wrap(t('updated_risk_policy_risk_computation_method', {
          old_risk_computation_method: risk_computation_method(old_action_data).to_s.humanize,
          new_risk_computation_method: risk_computation_method(new_action_data).to_s.humanize
        }))
      end

      def add_updated_condition_data_for_policy(humanized_changes, condition_data)
        old_condition_data, new_condition_data = condition_data[0], condition_data[1]
        old_condition_data_match_key, new_condition_data_match_key = old_condition_data.keys.first, new_condition_data.keys.first
        humanized_changes << Array.wrap(t('updated_risk_policy_match_condition', { old_match_condition: old_condition_data_match_key.to_s.humanize, new_match_condition: new_condition_data_match_key.to_s.humanize })) if old_condition_data_match_key != new_condition_data_match_key

        old_condition_name_hash_values = old_condition_data[old_condition_data_match_key].to_h { |c| [c[:name], { operator: c[:operator], value: c[:value], label: get_display_name_for_entry(c) }] }
        new_condition_name_hash_values = new_condition_data[new_condition_data_match_key].to_h { |c| [c[:name], { operator: c[:operator], value: c[:value], label: get_display_name_for_entry(c) }] }

        new_added_conditions_for_field = new_condition_name_hash_values.keys - old_condition_name_hash_values.keys
        new_removed_conditions_for_field = old_condition_name_hash_values.keys - new_condition_name_hash_values.keys
        new_modified_conditions_for_field = (new_condition_name_hash_values.keys & old_condition_name_hash_values.keys).select { |name| old_condition_name_hash_values[name] != new_condition_name_hash_values[name] }

        new_added_conditions_for_field.each do |condition_name|
          humanized_changes << Array.wrap(t('added_risk_policy_condition', { parameter_name: translated_label(condition_name), operator: get_translated_operator(new_condition_name_hash_values[condition_name][:operator]), value: new_condition_name_hash_values[condition_name][:label] }))
        end

        new_removed_conditions_for_field.each do |condition_name|
          humanized_changes << Array.wrap(t('removed_risk_policy_condition', {parameter_name: translated_label(condition_name), operator: get_translated_operator(old_condition_name_hash_values[condition_name][:operator]), value: old_condition_name_hash_values[condition_name][:label]}))
        end

        new_modified_conditions_for_field.each do |condition_name|
          humanized_changes << Array.wrap(t('updated_risk_policy_condition', {parameter_name: translated_label(condition_name), old_operator: get_translated_operator(old_condition_name_hash_values[condition_name][:operator]), old_value: old_condition_name_hash_values[condition_name][:label], new_operator: get_translated_operator(new_condition_name_hash_values[condition_name][:operator]), new_value: new_condition_name_hash_values[condition_name][:label]}))
        end
      end

      def append_create_detail_lines(humanized_changes)
        model_changes = get_creation_model_changes

        description = model_changes.dig(:description)
        set_description(humanized_changes, description) if description.present?

        condition_data = model_changes.dig(:condition_data)
        condition_data.each do |match_condition, list_of_conditions|
          humanized_changes << Array.wrap(t('set_risk_policy_match_condition', { match_condition: match_condition.to_s.humanize }))
          newly_added_condition_data_for_policy(humanized_changes, list_of_conditions)
        end

        humanized_changes << Array.wrap(t('risk_policy_risk_computation_method', { risk_computation_method: risk_computation_method(model_changes.dig(:action_data)).to_s.humanize }))
        newly_added_risk_profile_for_policy(humanized_changes, model_changes.dig(:action_data))
        newly_added_survey_for_policy(humanized_changes, model_changes.dig(:action_data))

        add_weightage_distribution_for_policy(humanized_changes, model_changes.dig(:action_data)) if risk_computation_method(model_changes.dig(:action_data)) == :weighted_average

        position = model_changes.dig(:position)
        humanized_changes << Array.wrap(t('set_risk_policy_position', { value: position.to_s })) if position.present?

        status = model_changes.dig(:status)
        humanized_changes << Array.wrap(t('set_risk_policy_status', { value: humanize_status(status) })) if status.present?

        active = model_changes.dig(:active)
        humanized_changes << Array.wrap(t('set_risk_policy_active', { value: humanize_active(active) })) unless active.nil?
      end

      def newly_added_condition_data_for_policy(humanized_changes, list_of_conditions)
        list_of_conditions.each do |condition|
          humanized_changes << Array.wrap(t('added_risk_policy_condition', {parameter_name: translated_label(condition[:name]), operator: get_translated_operator(condition[:operator]), value: get_display_name_for_entry(condition)}))
        end
      end

      def newly_added_risk_profile_for_policy(humanized_changes, action_data)
        risk_profile = action_data.dig(:risk_assessment_sources, :risk_profile)
        humanized_changes << Array.wrap(t('enable_risk_profile_for_policy', { risk_profile_name: get_display_name_for_entry(risk_profile) })) if risk_profile.dig(:enabled)
      end

      def newly_added_survey_for_policy(humanized_changes, action_data)
        survey = action_data.dig(:risk_assessment_sources, :survey)
        humanized_changes << Array.wrap(t('enable_survey_for_policy', { survey_name: get_display_name_for_entry(survey) })) if survey.dig(:enabled)
      end

      def add_weightage_distribution_for_policy(humanized_changes, action_data)
        risk_profile_weight = action_data.dig(:risk_assessment_sources, :risk_profile, :weight)
        survey_weight = action_data.dig(:risk_assessment_sources, :survey, :weight)
        humanized_changes << Array.wrap(t('risk_profile_weight_distribution', { risk_profile_weight_distribution: risk_profile_weight.to_s })) if risk_profile_weight.present?
        humanized_changes << Array.wrap(t('risk_survey_weight_distribution', { survey_weight_distribution: survey_weight.to_s })) if survey_weight.present?
      end

      def risk_computation_method(action_data)
        weightable_distribution = action_data.dig(:weightable_distribution)
        return RISK_COMPUTATION_METHOD.key(weightable_distribution) || TransformerConstants::NONE
      end

      POLICY_STATUS_DISPLAY = {
        'published' => 'Save and publish',
        'draft' => 'Save as draft'
      }.freeze

      def humanize_status(val)
        POLICY_STATUS_DISPLAY[val.to_s] || val.to_s.humanize
      end

      def humanize_active(val)
        val ? 'Enabled' : 'Disabled'
      end

      def get_display_name_for_entry(entry)
        display_key = (entry.key?(:label) && entry[:label].present?) ? :label : :value
        return entry[display_key].join(', ') if entry[display_key].is_a?(Array)
        entry[display_key].to_s
      end

      def translated_label(key)
        return '' if key.blank?

        key_sym = key.to_sym
        return get_translation_keys[key_sym] if get_translation_keys.key?(key_sym)

        key_str = key.to_s
        custom_field = risk_policy_custom_field_for(key_str)
        return custom_field.label if custom_field
        planning_field = risk_policy_planning_field_for(key_str)
        return planning_field.label if planning_field
        nested_field = risk_policy_nested_field_for(key_str)
        return nested_field.label if nested_field
        key_str.humanize
      end

      def risk_policy_custom_field_for(key)
        ff_col = key.starts_with?(Import::CustomField::GLOBAL_COMMON_PREFIX) ||
                 key.starts_with?(Itil::ChangeField::MSCF_COL_PREFIX) ||
                 key.starts_with?(Itil::ChangeField::LF_VIR_COL_PREFIX)
        col = ff_col ? :prefered_ff_col : :name
        account.change_fields_from_cache.detect { |f| f.safe_send(col) == key }
      end

      def risk_policy_nested_field_for(key)
        account.change_nested_fields_from_cache
               .map(&:nested_fields).flatten
               .detect { |f| f.name == key }
      end

      def risk_policy_planning_field_for(key)
        account.change_planning_fields_from_cache.detect { |f| f.name == key }
      end

      def get_translated_operator(operator_key)
        return '' if operator_key.blank?

        operator_sym = operator_key.to_sym
        if (va_operator = Va::Constants.operator_list[operator_sym])
          va_operator.downcase
        elsif (date_range_operator = DATE_RANGE_OPERATORS[operator_sym])
          I18n.t("audit_log.jolt_common.module.risk_policy.operators.#{date_range_operator}")
        else
          operator_key.to_s.humanize.downcase
        end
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

      def normalize_change_values(changes)
        return changes if changes.blank?
        changes.each do |key, value|
          next unless ::Policy::Constants::POLICY_DETAIL_SERIALIZED_JSON_FIELDS.include?(key.to_sym)
          value[0] = json_parse_value(value[0]) if value[0].present?
          value[1] = json_parse_value(value[1]) if value[1].present?
        end
        changes
      end

      def set_description(humanized_changes, description)
        humanized_changes << Array.wrap(t('set_attribute_as_bold', { attribute_name: module_level_translation('description'), attribute_val: description.to_s }))
      end

      def json_parse_value(value)
        parsed = value.is_a?(String) ? JSON.parse(value) : value
        parsed.deep_symbolize_keys
      rescue JSON::ParserError
        value
      end
    end
  end
end

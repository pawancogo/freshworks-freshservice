# frozen_string_literal: true
# It is used to transform the audit log for the enhanced level agreement by overriding the base level agreement transformer
module AuditLog
  module Transformers
    module EnhancedLevelAgreement
      include AuditLog::Transformers::BaseLevelAgreement

      # Date range operators that are not included in Va::Constants.operator_list
      DATE_RANGE_OPERATORS = {
        is_in_the_range: 'between'
      }.freeze

      def condition_changes_v2(state_change, condition_type)
        state_change.each do |key, values|
          values.each do |value|
            set_evaluate_on_entity(value)
            @humanized_changes << "<div>#{enhanced_condition_value_v2(key, value, condition_type)}</div>" if value[:operator].present?
          end
        end
      end

      def enhanced_condition_value_v2(key, value, condition_type)
        operator = value[:operator]
        actual_value = value[:value]

        old_operator = get_translated_operator(operator[0])
        new_operator = get_translated_operator(operator[1])

        old_value = translate_value_for_context(actual_value[0], key, condition_type) if actual_value.present? && actual_value[0].present?
        new_value = translate_value_for_context(actual_value[1], key, condition_type) if actual_value.present? && actual_value[1].present?

        enhanced_translated_value(old_operator, new_operator, key, old_value, new_value)
      end

      private

      def get_translated_operator(operator_key)
        return if operator_key.blank?
        operator_sym = operator_key.to_sym

        if (va_operator = Va::Constants.operator_list[operator_sym])
          va_operator.downcase
        elsif (date_range_operator = DATE_RANGE_OPERATORS[operator_sym])
          I18n.t("js_translations.filter_component.operators.#{date_range_operator}")
        end
      end

      def translate_value_for_context(value, key, condition_type)
        if condition_type.eql?(:requester_field_conditions)
          # User field context
          translate_user_field_values(value, key)
        else
          # Regular condition context
          translate_default_field_values(value, key, @evaluate_on)
        end
      end

      def enhanced_translated_value(old_operator, new_operator, key, old_value, new_value)
        trans_value = []

        if old_operator.present?
          if old_value.present?
            trans_value << t('update.deleted', module: @evaluate_on.capitalize) +
              t('create.new_condition_set', {
                label: translated_label(key),
                operator: old_operator,
                condition: old_value
              })
          else
            trans_value << t('update.deleted', module: @evaluate_on.capitalize) +
              t('create.condition_with_no_value', {
                label: translated_label(key),
                operator: old_operator
              })
          end
        end

        if new_operator.present?
          if new_value.present?
            trans_value << t('create.added', module: @evaluate_on.capitalize) +
              t('create.new_condition_set', {
                label: translated_label(key),
                operator: new_operator,
                condition: new_value
              })
          else
            trans_value << t('create.added', module: @evaluate_on.capitalize) +
              t('create.condition_with_no_value', {
                label: translated_label(key),
                operator: new_operator
              })
          end
        end

        trans_value.to_sentence
      end
    end
  end
end

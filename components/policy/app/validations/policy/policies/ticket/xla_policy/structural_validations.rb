# frozen_string_literal: true
module Policy
  module Policies
    module Ticket
      module XlaPolicy
        module StructuralValidations
          private

          def validate_escalations_structure
            return if escalations.blank?

            errors.add(:escalations, 'must be a hash') unless escalations.is_a?(Hash)
          end

          def validate_action_data_structure
            theme_weightages = action_data[:theme_weightages]
            return if invalid_hash_and_add_error?(theme_weightages, :action_data, 'must include theme_weightages (hash)')

            conditions_hash = action_data[:conditions]
            return if invalid_hash_and_add_error?(conditions_hash, :action_data, 'conditions payload must be a hash')
          end

          def validate_condition_data_structure
            errors.add(:condition_data, 'must have :any or :all key') unless condition_data.key?(:any) || condition_data.key?(:all)

            validate_condition_array(:any)
            validate_condition_array(:all)
          end

          def validate_condition_array(key)
            return unless condition_data.key?(key)

            val = condition_data[key]
            errors.add(:condition_data, ":#{key} must be an array") unless val.is_a?(Array)
          end

          def validate_theme_weightages_sum
            theme_weightages = action_data[:theme_weightages]
            return if validate_theme_weightages_allowed_keys_only(theme_weightages)

            validate_theme_weightages_values_and_sum(theme_weightages)
          end

          def validate_action_conditions_top_level_only_all
            conditions_hash = action_data[:conditions]
            errors.add(:action_data, 'conditions must use "all" at the top level; "any" is not supported') if conditions_hash.key?(:any)
            errors.add(:action_data, 'conditions must include "all" key') unless conditions_hash.key?(:all)
          end

          def validate_themes_and_rules
            conditions_all = action_data[:conditions][:all]
            return if invalid_array_and_add_error?(conditions_all, :action_data, 'conditions :all must be an array')

            theme_weightages = action_data[:theme_weightages]
            theme_with_rules = {}

            conditions_all.each.with_index do |item, idx|
              unless item.is_a?(Hash)
                errors.add(:action_data, "conditions[:all][#{idx}] must be a hash, got #{item.class}")
                next
              end

              item.each do |theme, rules|
                unless ::Policy::Constants::XLA_ACTION_THEMES.include?(theme)
                  errors.add(:action_data,
                             "invalid theme in conditions: #{theme}. Allowed: #{::Policy::Constants::XLA_ACTION_THEMES.join(', ')}")
                  next
                end

                theme_with_rules[theme] = rules
                validate_theme_rules(rules, theme)
              end
            end
            check_theme_weight_consistency(theme_weightages, theme_with_rules) if theme_with_rules.present?
          end

          def validate_theme_weightages_allowed_keys_only(theme_weightages)
            allowed      = ::Policy::Constants::XLA_ACTION_THEMES
            invalid_keys = theme_weightages.keys - allowed
            return false if invalid_keys.empty?

            errors.add(:action_data, "theme_weightages must only use allowed themes: #{allowed.join(', ')}. " \
                                     "Unsupported: #{invalid_keys.join(', ')}")
            true
          end

          def validate_theme_weightages_values_and_sum(theme_weightages)
            sum = 0
            missing_or_invalid = false
            negative_themes = []

            ::Policy::Constants::XLA_ACTION_THEMES.each do |theme|
              weight = theme_weightages[theme]
              unless numeric?(weight)
                errors.add(:action_data, "theme_weightages must include a numeric value for '#{theme}'")
                missing_or_invalid = true
                next
              end
              value = BigDecimal(weight.to_s)
              negative_themes << theme if value.negative?
              sum += value
            end
            return if missing_or_invalid

            if negative_themes.any?
              errors.add(:action_data, "theme_weightages cannot be negative: #{negative_themes.join(', ')}")
              return
            end

            errors.add(:action_data, 'theme_weightages total must equal 100') unless sum == 100
          end

          def validate_theme_rules(rules, theme)
            return unless rules.is_a?(Hash)

            allowed_rules = ::Policy::Constants::XLA_THEME_RULES[theme]
            rules.each_key do |rule_name|
              next if allowed_rules.include?(rule_name)

              errors.add(:action_data,
                         "invalid rule '#{rule_name}' for theme '#{theme}'. Allowed: #{allowed_rules.join(', ')}")
            end
          end

          def check_theme_weight_consistency(theme_weightages, theme_with_rules)
            ::Policy::Constants::XLA_ACTION_THEMES.each do |theme|
              weight = BigDecimal(theme_weightages[theme].to_s)
              rules = theme_with_rules[theme]

              if weight.zero?
                validate_zero_weight_theme(theme, rules)
              else
                validate_positive_weight_theme(theme, rules)
              end
            end
          end

          def validate_zero_weight_theme(theme, rules)
            return if rules.nil? || (rules.is_a?(Hash) && rules.empty?)

            errors.add(:action_data, "theme '#{theme}' has zero weightage and must not contain rules")
          end

          def validate_positive_weight_theme(theme, rules)
            unless rules.is_a?(Hash) && rules.any?
              errors.add(:action_data, "theme '#{theme}' has positive weightage but no rules defined and it should be hash")
              return
            end

            return if rules.any? { |_, rule_block| rule_block.is_a?(Hash) && rule_has_deductions?(rule_block) }
            errors.add(:action_data,  I18n.t('xla_policies.api_errors.atleast_one_deduction_rule', theme: theme))
          end
        end
      end
    end
  end
end

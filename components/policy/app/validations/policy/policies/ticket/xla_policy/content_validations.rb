# frozen_string_literal: true

module Policy
  module Policies
    module Ticket
      module XlaPolicy
        module ContentValidations
          private

          def validate_rule_block_content
            each_rule_block do |rule_block, theme, rule_name|
              unless rule_block.is_a?(Hash)
                errors.add(:action_data, "theme '#{theme}' rule '#{rule_name}': must be a hash")
                next
              end

              next unless validate_rule_block_sections(rule_block, theme, rule_name)

              check_score_signs(rule_block, theme, rule_name)
            end
          end

          def validate_rule_block_sections(rule_block, theme, rule_name)
            context = "theme '#{theme}' rule '#{rule_name}'"
            return false unless validate_section_types(rule_block, context)
            return false unless validate_section_keys(rule_block, context)

            deductions_any = rule_block[:deductions][:any]
            rewards_any = rule_block[:rewards][:any]
            return true unless deductions_any.empty? && rewards_any.empty?

            errors.add(:action_data, "#{context}: deductions or rewards must contain at least one condition")
            false
          end

          def validate_section_types(rule_block, context)
            ok = true
            unless rule_block[:deductions].is_a?(Hash)
              errors.add(:action_data, "#{context}: deductions must be a hash")
              ok = false
            end
            unless rule_block[:rewards].is_a?(Hash)
              errors.add(:action_data, "#{context}: rewards must be a hash")
              ok = false
            end
            ok
          end

          def validate_section_keys(rule_block, context)
            ok = true
            rule_block.each do |condition_key, rule|
              if rule.key?(:all)
                errors.add(:action_data, "#{context}: #{condition_key} cannot use 'all'; only 'any' is allowed")
                ok = false
              end
              unless rule[:any].is_a?(Array)
                errors.add(:action_data, "#{context}: #{condition_key}[:any] must be an array")
                ok = false
              end
            end
            ok
          end

          def check_score_signs(rule_block, theme, rule_name)
            check_section_scores(rule_block[:rewards],    'rewards',    :positive, theme, rule_name)
            check_section_scores(rule_block[:deductions], 'deductions', :negative, theme, rule_name)
          end

          def check_section_scores(section, name, sign, theme, rule_name)
            context = "theme '#{theme}' rule '#{rule_name}'"
            conditions = section[:any]
            conditions.each do |cond|
              unless cond.is_a?(Hash) && cond.key?(:score) && cond[:score].is_a?(Integer)
                errors.add(:action_data, "#{context}: #{cond} should be hash and must contain valid score value")
                next
              end
              invalid_section_score = (sign == :positive) ? cond[:score].to_i <= 0 : cond[:score].to_i >= 0
              errors.add(:action_data, "#{context}: #{name}: condition #{cond} must contain only #{sign} scores") if invalid_section_score
            end
          end
        end
      end
    end
  end
end

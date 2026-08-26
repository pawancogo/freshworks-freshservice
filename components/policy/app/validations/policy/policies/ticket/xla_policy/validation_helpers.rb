# frozen_string_literal: true

module Policy
  module Policies
    module Ticket
      module XlaPolicy
        module ValidationHelpers
          private

          def invalid_hash_and_add_error?(value, error_attr, message)
            return false if value.is_a?(Hash) && value.present?

            errors.add(error_attr, message)
            true
          end

          def invalid_array_and_add_error?(value, error_attr, message)
            return false if value.is_a?(Array) && value.any?

            errors.add(error_attr, message)
            true
          end

          def each_rule_block
            all_array = action_data.dig(:conditions, :all)
            all_array.each do |theme_block|
              theme_block.each do |theme, rules|
                rules.each do |rule_name, rule_block|
                  yield(rule_block, theme, rule_name)
                end
              end
            end
          end

          def rule_has_deductions?(rule_block)
            deductions_any = rule_block[:deductions].is_a?(Hash) ? rule_block[:deductions][:any] : nil
            return deductions_any.is_a?(Array) && deductions_any.any?
          end

          def numeric?(val)
            return false if val.nil?

            Float(val)
            true
          rescue ArgumentError, TypeError
            false
          end
        end
      end
    end
  end
end

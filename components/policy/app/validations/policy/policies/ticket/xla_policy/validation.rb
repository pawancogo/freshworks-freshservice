# frozen_string_literal: true

module Policy
  module Policies
    module Ticket
      module XlaPolicy
        class Validation < ::Policy::Policies::BaseValidation
          include ValidationHelpers
          include StructuralValidations
          include ContentValidations

          attr_accessor :escalations

          # Tier 1: presence/type of top-level fields (always runs)
          validate :validate_escalations_structure
          validate :validate_action_data_structure, if: :action_data_valid?
          validate :validate_condition_data_structure, if: :condition_data_valid?

          # Tier 2: shape — keys, values, structural consistency
          validate :validate_theme_weightages_sum,          if: :action_data_valid?
          validate :validate_action_conditions_top_level_only_all, if: :action_data_valid?
          validate :validate_themes_and_rules,              if: :action_data_valid?

          # Tier 3: content — single-pass rule-level validation
          validate :validate_rule_block_content,            if: :action_data_valid?

          private

          def action_data_valid?
            errors[:action_data].empty?
          end

          def condition_data_valid?
            errors[:condition_data].empty?
          end
        end
      end
    end
  end
end

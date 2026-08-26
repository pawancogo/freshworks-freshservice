# frozen_string_literal: true

module Policy
  module Policies
    module Change
      module RiskPolicy
        class Validation < ::Policy::Policies::BaseValidation
          validate :validate_condition_data_structure
          validate :validate_action_data_structure

          private

          def validate_condition_data_structure
            return if condition_data.blank? || !condition_data.is_a?(Hash)

            data = condition_data.with_indifferent_access

            errors.add(:condition_data, 'must have :any or :all key') unless data.key?(:any) || data.key?(:all)

            validate_condition_key(data, :any)
            validate_condition_key(data, :all)
          end

          def validate_condition_key(data, key)
            errors.add(:condition_data, ":#{key} must be an array") if data[key].present? && !data[key].is_a?(Array)
          end

          def validate_action_data_structure
            return if action_data.blank? || !action_data.is_a?(Hash)

            validate_risk_assessment_sources
          end

          def validate_risk_assessment_sources
            data = action_data.with_indifferent_access
            sources = data[:risk_assessment_sources]
            return if sources.blank?

            unless sources.is_a?(Hash)
              errors.add(:action_data, 'risk_assessment_sources must be a hash')
              return
            end

            sources = sources.with_indifferent_access
            validate_source_structure(sources[:risk_profile], 'risk_profile')
            validate_source_structure(sources[:survey], 'survey')
          end

          def validate_source_structure(entry, name)
            return if entry.blank?

            unless entry.is_a?(Hash)
              errors.add(:action_data, "risk_assessment_sources.#{name} must be a hash")
              return
            end

            entry = entry.with_indifferent_access

            return unless entry[:weight].present? && !entry[:weight].is_a?(Numeric)

            errors.add(:action_data, "risk_assessment_sources.#{name}.weight must be a number")
          end
        end
      end
    end
  end
end

# frozen_string_literal: true

module Change
  module RiskManagement
    class FilterComponentValidation < ::ApiValidation
      include ::Change::RiskManagement::Constants

      attr_accessor :modules, :context_type

      validates :modules, data_type: { rules: Array, allow_nil: true }, on: [:filter_component_source_data]
      validate :validate_modules_content, on: [:filter_component_source_data]

      validates :context_type, data_type: { rules: String, allow_nil: true }, on: [:filter_component_source_data]
      validate :validate_context_type_content, on: [:filter_component_source_data]

      private

      def validate_modules_content
        return if modules.blank? || !modules.is_a?(Array)

        invalid_modules = modules.reject { |mod| SUPPORTED_MODULES.include?(mod) }
        errors.add(:modules, :not_included, list: SUPPORTED_MODULES.join(', ')) if invalid_modules.any?
      end

      def validate_context_type_content
        return if context_type.blank? || !context_type.is_a?(String)
        return if SUPPORTED_CONTEXT_TYPES.include?(context_type)

        errors.add(:context_type, :not_included, list: SUPPORTED_CONTEXT_TYPES.join(', '))
      end
    end
  end
end

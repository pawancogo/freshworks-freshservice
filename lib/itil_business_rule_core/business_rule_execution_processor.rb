# frozen_string_literal: true

module ItilBusinessRuleCore
  class BusinessRuleExecutionProcessor
    # 1. Executes business rules.
    # 2. If params validation has errors, remove unmandated fields from errors
    # 3. If errors still exist after exclusion, return/render them
    # 4. If business rule result has errors, return/render them
    # 5. Otherwise, continue (success)

    attr_reader :br_validator, :params_validator, :options

    def initialize(br_validator:, params_validator: nil, options: {})
      @br_validator = br_validator
      @params_validator = params_validator
      @options = options
    end

    def execute
      br_result = br_validator.validate

      if exclude_unmandated_fields?
        remove_unmandated_field_errors(br_result)
        return params_validator if params_validator.errors.any?
      end

      br_result
    end

    private

    def remove_unmandated_field_errors(br_result)
      br_excluded_fields = fields_to_exclude_from_validator(br_result)
      return if br_excluded_fields.empty?

      fields_to_remove = params_validator.errors.each_with_object([]) do |error, fields|
        next unless error_options_present?(error, br_excluded_fields)

        fields << error.attribute.to_sym
      end

      fields_to_remove.each { |field| params_validator.errors.delete(field) }
    end

    def fields_to_exclude_from_validator(br_result)
      (br_unmandated_fields(br_result) + br_exclusion_fields).uniq
    end

    def br_unmandated_fields(br_result)
      return [] unless br_result.response.dig(:field_states)

      ::ItilBusinessRuleCore::ControllerUtil.unmandated_fields(
        field_states: br_result.response[:field_states],
        field_mappings: field_mappings
      )
    end

    def br_exclusion_fields
      return [] unless options[:br_validation_excludes]

      excluded_fields = ::ItilBusinessRuleCore::ExclusionFieldExtractor.extract(options[:br_validation_excludes])

      # Ember passing the key as description in the br_validation_excludes JWT but business rules logic based on description_html
      excluded_fields << "description_html" if excluded_fields.include?("description")
      excluded_fields
    end

    def error_options_present?(error, excluded_fields)
      return false unless error.options

      (error.options[:code] == :missing_field || error.options[:expected_data_type].present?) && excluded_fields.include?(mapped_field(error))
    end

    def exclude_unmandated_fields?
      options[:exclude_unmandated_fields] && params_validator&.errors.any?
    end

    def mapped_field(error)
      field_mappings.fetch(error.attribute, error.attribute).to_s
    end

    def field_mappings
      @_field_mappings ||= options[:br_field_mappings] || {}
    end
  end
end

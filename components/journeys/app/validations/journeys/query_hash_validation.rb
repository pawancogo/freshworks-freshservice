# frozen_string_literal: true
module Journeys
  class QueryHashValidation < ApiValidation
    # Core query fields
    attr_reader :condition, :operator, :value, :type, :datasource, :module_type
    # Additional fields for advanced nested filters
    attr_reader :all, :any, :nested_fields, :options

    # Grouping conditions that don't require operator/value
    GROUPING_CONDITIONS = %w[basic-filters advanced-filters].freeze

    validates :condition, required: true, data_type: { rules: String }
    validates :operator, required: true, data_type: { rules: String }, custom_inclusion: { in: Journeys::JourneysFilterConstants.all_operators }, unless: :grouping_condition?
    validates :type, data_type: { rules: String }, custom_inclusion: { in: Journeys::JourneysFilterConstants.query_type_options }, unless: :grouping_condition?
    validates :value, required: true, unless: -> { grouping_condition? || value_optional_operator? }

    validate :request_field_condition_and_type, if: -> { errors[:condition].blank? && errors[:type].blank? && !grouping_condition? }
    validate :date_field_value, if: :date_field?
    validate :validate_grouping_condition, if: :grouping_condition?
    validate :validate_nested_fields, if: -> { nested_fields.present? }

    def initialize(query)
      super(query)
    end

    # Check if this is a grouping condition (basic-filters, advanced-filters)
    def grouping_condition?
      GROUPING_CONDITIONS.include?(condition)
    end

    # Check if operator doesn't require a value
    def value_optional_operator?
      %w[is_empty is_not_empty].include?(operator)
    end

    private

    def request_field_condition_and_type
      return errors.add(:type, :'is invalid') unless type

      default_conditional_fields = "::#{module_type}::#{module_type}FilterConstants".constantize.default_conditional_fields
      return errors.add(:condition, :'is invalid') if type.eql?('default') && !default_conditional_fields.include?(condition)
    end

    def date_field_value
      return unless value.is_a?(Hash)
      errors.add(:value, :query_hash_dependent_value_missing) if value['from'].blank? || value['to'].blank?
    end

    def date_field?
      %w[created_at planned_start_date planned_end_date].include?(condition) &&
        %w[with_in in_between is_greater_than].include?(operator) &&
        ParamsHelper.hash_like?(value)
    end

    def array_operator?
      Journeys::JourneysFilterConstants.array_valued_operators.include?(operator)
    end

    # Validate grouping condition structure (basic-filters, advanced-filters)
    # Allow empty all/any arrays ([])
    def validate_grouping_condition
      return if all.is_a?(Array) || any.is_a?(Array)

      errors.add(:condition, 'grouping condition must have all or any array')
    end

    # Validate nested_fields structure; allow empty all/any arrays ([])
    def validate_nested_fields
      unless nested_fields.is_a?(Hash)
        errors.add(:nested_fields, 'must be a hash')
        return
      end

      has_all = nested_fields['all'].is_a?(Array)
      has_any = nested_fields['any'].is_a?(Array)
      return if has_all || has_any

      errors.add(:nested_fields, 'must have all or any array')
    end
  end
end

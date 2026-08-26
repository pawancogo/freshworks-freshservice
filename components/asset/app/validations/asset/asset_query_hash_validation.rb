# frozen_string_literal: true
module Asset
  class AssetQueryHashValidation < ApiValidation
    attr_reader :condition, :operator, :value, :type

    validates :condition, required: true, data_type: { rules: String }
    validates :operator, required: true, data_type: { rules: String }, custom_inclusion: { in: Itil::ItilFilterConstants.all_operators }
    validates :type, data_type: { rules: String }, custom_inclusion: { in: Itil::ItilFilterConstants.query_type_options }
    validates :value, required: true
    validates :value, data_type: { rules: Array }, array: { data_type: { rules: String } }, if: -> { array_operator? }
    validates :value, data_type: { rules: Array }, array: { data_type: { rules: Hash } }, if: -> { array_operator? }
    validate :itil_field_condition_and_type
    validate :date_field_value, if: :date_field?

    def initialize(query, default_field_names, custom_field_names)
      super(query)
      @default_field_names = default_field_names
      @custom_field_names = custom_field_names
    end

    private

    def itil_field_condition_and_type
      errors.add(:type, :"is invalid") and return unless type
      if type.eql?('default') && !@default_field_names.include?(condition)
        errors.add(:condition, :"is invalid")
      elsif type.eql?('custom_field') && !@custom_field_names.include?(condition)
        errors.add(:condition, :"is invalid")
      end
    end

    def date_field_value
      errors.add(:value, :query_hash_dependent_value_missing) if value['from'].blank? || value['to'].blank?
    end

    def date_field?
      (condition.eql?('created_at') || condition.eql?('planned_start_date') || condition.eql?('planned_end_date')) && operator.eql?('is_greater_than') && ParamsHelper.hash_like?(value)
    end

    def array_operator?
      Itil::ItilFilterConstants.array_valued_operators.include?(operator)
    end
  end
end

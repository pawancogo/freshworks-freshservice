# frozen_string_literal: true
class WorkspaceFilterQueryHashValidation < ApiValidation
  include LookupFields::HandlerMethods
  attr_reader :condition, :operator, :value, :type

  validates :condition, required: true, data_type: { rules: String }
  validates :operator, required: true, data_type: { rules: String }, custom_inclusion: { in: WorkspaceFilterConstants.all_operators }
  validates :type, data_type: { rules: String }, custom_inclusion: { in: WorkspaceFilterConstants.query_type_options }
  validates :value, required: true
  validates :value, data_type: { rules: Array }, array: { data_type: { rules: String } }, if: -> { array_operator? }
  validate :field_condition_and_type, if: -> { errors[:condition].blank? && errors[:type].blank? }
  validate :date_field_value, if: :date_field?

  def initialize(query, custom_field_names)
    super(query)
    @custom_field_names = custom_field_names
  end

  private

  def field_condition_and_type
    return add_type_error unless type

    if type.eql?('default')
      validate_default_condition
    elsif type.eql?('custom_field')
      validate_custom_field_condition
    end

    log_condition_error if errors[:condition].present?
  end

  def add_type_error
    errors.add(:type, :"is invalid")
  end

  def validate_default_condition
    return if WorkspaceFilterConstants.default_conditional_fields.include?(condition)
    errors.add(:condition, :"is invalid")
  end

  def validate_custom_field_condition
    return if @custom_field_names.include?(condition)
    errors.add(:condition, :"is invalid")
  end

  def log_condition_error
    Rails.logger.tagged('MF-VALIDATION-ERROR') do
      Rails.logger.info("Error - Verify custom fields: #{condition}, #{@custom_field_names.inspect}")
    end
  end

  def date_field_value
    errors.add(:value, :query_hash_dependent_value_missing) if value['from'].blank? || value['to'].blank?
  end

  def date_field?
    (condition.eql?('created_at') || condition.eql?('updated_at')) && operator.eql?('is_greater_than') && ParamsHelper.hash_like?(value)
  end

  def array_operator?
    WorkspaceFilterConstants.array_valued_operators.include?(operator)
  end
end

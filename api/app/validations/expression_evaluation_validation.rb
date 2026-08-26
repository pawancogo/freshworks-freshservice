# frozen_string_literal: true

class ExpressionEvaluationValidation < ApiValidation
  attr_accessor :expr, :return_type, :operand_values, :formulas

  validates :expr, data_type: { rules: String, required: true }, on: %i[validate evaluate]
  validates :return_type, data_type: { rules: String, required: true }, custom_inclusion: { in: Va::Expression::Constants::VALID_RETURN_TYPES }, on: %i[validate evaluate]

  validates :operand_values, data_type: { rules: Hash, required: true }, on: %i[evaluate bulk_evaluate]

  validates :formulas, data_type: { rules: Array, required: true }, on: :bulk_evaluate
  validate :validate_formulas_structure, on: :bulk_evaluate, if: -> { formulas.present? }

  def attributes_to_be_stripped
    %w[expr]
  end

  private

  def validate_formulas_structure
    return unless formulas.is_a?(Array)

    index = 0
    while index < formulas.length
      formula = formulas[index]
      validate_formula_expr(formula, index)
      validate_formula_return_type(formula, index)
      index += 1
    end
  end

  def validate_formula_expr(formula, index)
    return if formula['expr'].present? || formula[:expr].present?

    errors.add(:formulas, I18n.t('api.expression_evaluation.formula_missing_expr', index: index))
  end

  def validate_formula_return_type(formula, index)
    return_type = formula['return_type'] || formula[:return_type]
    return add_missing_return_type_error(index) if return_type.blank?

    add_invalid_return_type_error(index, return_type) unless valid_return_type?(return_type)
  end

  def add_missing_return_type_error(index)
    errors.add(:formulas, I18n.t('api.expression_evaluation.formula_missing_return_type', index: index))
  end

  def add_invalid_return_type_error(index, return_type)
    errors.add(:formulas, I18n.t('api.expression_evaluation.formula_invalid_return_type', index: index, return_type: return_type))
  end

  def valid_return_type?(return_type)
    Va::Expression::Constants::VALID_RETURN_TYPES.include?(return_type)
  end

  def set_instance_variables(request_params)
    safe_params = request_params.reject { |key, _| key.to_s.include?('.') }

    safe_params.each do |field, value|
      instance_variable_set("@#{field}", value)
    end

    @operand_values = request_params[:operand_values] if request_params.key?(:operand_values)
    @formulas = request_params[:formulas] if request_params.key?(:formulas)
  end
end

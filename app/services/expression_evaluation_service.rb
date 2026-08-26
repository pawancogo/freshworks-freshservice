# frozen_string_literal: true

class ExpressionEvaluationService
  include ActsAs::Form::EvalservHttpMethods
  include Formserv::Common::ServiceHelperMethods
  include FormService::Formula::Utils

  REPLACE_BRACES = {"'{{" => '#{', "}}'" => '}', '{{' => '#{', '}}' => '}'}.freeze
  INVALID_RETURN_TYPE_ERROR_CODE = 1512.freeze
  DEFAULT_CAST_OPERAND_TYPES = { 'text' => %w[number boolean] }.freeze

  def self.call(action:, params:)
    new.call(action: action, params: params)
  end

  def call(action:, params:)
    case action
    when :validate, :evaluate
      execute_expression_request(action, params)
    when :bulk_evaluate
      execute_bulk_evaluate_request(params)
    else
      raise ArgumentError, "Unknown action: #{action}"
    end
  end

  private

  def execute_expression_request(action, params)
    begin
      data = prepare_formserv_data(params)
      url = get_endpoint_url(action, data)
      Rails.logger.info("Formserv method call, action: #{action}, params: #{params}, data: #{data}")
      response = evalserv_post_method(url, data)
      handle_response(response, action, params[:return_type])
    rescue => ex
      Rails.logger.error("Error in ExpressionEvaluationService for action:: #{action}, err:: #{ex.message}")
      handle_service_exception(action)
    end
  end

  def get_endpoint_url(action, request_payload = nil)
    case action
    when :validate
      base = Formserv::Config.evalserv_validate_url
      strict_operand_types_in_payload?(request_payload) ? base : "#{base}?type=weak"
    when :evaluate
      Formserv::Config.evalserv_evaluate_url
    when :bulk_evaluate
      Formserv::Config.evalserv_bulk_evaluate_url
    end
  end

  def strict_operand_types_in_payload?(request_payload)
    request_payload.is_a?(Hash) && request_payload[:operand_data_types].present?
  end

  def handle_service_exception(action)
    {
      success: false,
      errors: [{ field: 'expr', message: I18n.t('api.expression_evaluation.internal_server_error'), code: 'internal_error' }]
    }
  end

  def handle_response(response, action_type, return_type = nil)
    if response.status == 429
      return {
        success: false,
        errors: [{ field: 'expr', message: I18n.t('api.expression_evaluation.rate_limit_error'), code: 'rate_limit' }]
      }
    end

    result = JSON.parse(response.body) rescue {}

    if response.status == 200
      base_response = { success: true }
      (action_type == :evaluate) ? base_response.merge(response: result) : base_response
    else
      transformed_error = transform_formserv_error(result, return_type)
      { success: false, errors: [transformed_error] }
    end
  end

  def transform_formserv_error(error, return_type)
    error_code = error['code']
    field = error['field'] || 'expr'

    message = if boolean_return_type_error?(error_code, return_type)
      I18n.t('catalog.category.item.custom_validation.invalid_return_type_boolean')
    else
      translation_key = "js_translations.wf_expression.error_codes.error_#{error_code}"
      I18n.t(translation_key, default: I18n.t('catalog.category.item.custom_validation.common_formserv_error'))
    end

    { 'field' => field, 'message' => message, 'code' => error_code }
  end

  def boolean_return_type_error?(error_code, return_type)
    error_code == INVALID_RETURN_TYPE_ERROR_CODE && return_type == 'boolean'
  end

  def prepare_formserv_data(params)
    {
      expr: sanitize_expression(params[:expr]),
      return_type: params[:return_type]
    }.tap do |data|
      cast_operand_types = resolve_cast_operand_types(params)
      data[:cast_operand_types] = cast_operand_types unless cast_operand_types.nil?
      data[:operand_values] = resolve_operand_placeholders(params[:expr], params[:operand_values]) if params[:operand_values].present?
      data[:operand_data_types] = params[:operand_data_types] if params[:operand_data_types].present?
      convert_placeholder_format(data)
    end
  end

  # Default: apply text→number/boolean casting. Caller can suppress by passing cast_operand_types: false.
  def resolve_cast_operand_types(params)
    return nil if params[:cast_operand_types] == false
    return params[:cast_operand_types] if params[:cast_operand_types].present?

    DEFAULT_CAST_OPERAND_TYPES
  end

  def resolve_operand_placeholders(expr, operand_values)
    result = {}
    operand_values.each do |key, value|
      clean_key = key.gsub(FormService::Formula::FieldConstants::STRIP_PLACEHOLDER_BRACES_REGEX, '')
      result[clean_key] = value
    end
    result
  end

  def convert_placeholder_format(data)
    return unless data[:expr]

    data[:expr] = +data[:expr]
    REPLACE_BRACES.each { |old_format, new_format| data[:expr].gsub!(old_format, new_format) }
  end

  # Bulk evaluation methods
  def execute_bulk_evaluate_request(params)
    begin
      data = prepare_bulk_formserv_data(params)
      url = get_endpoint_url(:bulk_evaluate)
      Rails.logger.info("Formserv bulk evaluate call, formulas count: #{data[:formulas].length}, inputs count: #{data[:inputs].length}")
      response = evalserv_post_method(url, data)
      handle_bulk_response(response)
    rescue => ex
      Rails.logger.error("Error in bulk ExpressionEvaluationService: #{ex.message}")
      handle_service_exception(:bulk_evaluate)
    end
  end

  def prepare_bulk_formserv_data(params)
    # params[:formulas] = [{ expr: '...', return_type: '...' }, ...]
    # params[:operand_values] = { 'name' => 'value', 'cf_field' => 'value', ... }
    formulas = params[:formulas].map do |formula|
      # Convert from liquid format ({{}}) to evalserv format (#{})
      data = { expr: sanitize_expression(formula[:expr]) }
      convert_placeholder_format(data)

      {
        expression: data[:expr],
        return_type: formula[:return_type]
      }
    end

    # Use operand_values directly from params (shared by all formulas)
    input = params[:operand_values] || {}

    data = {
      formulas: formulas,
      inputs: [input]
    }
    cast = resolve_cast_operand_types(params)
    data[:cast_operand_types] = cast unless cast.nil?
    data
  end

  def handle_bulk_response(response)
    if response.status == 429
      retry_after_seconds = response.headers['retry-after']&.to_i
      return {
        success: false,
        errors: [{ field: 'expr', message: I18n.t('api.expression_evaluation.rate_limit_error'), code: 'rate_limit' }],
        retry_after_seconds: retry_after_seconds
      }
    end

    result = JSON.parse(response.body) rescue {}

    if response.status == 200 && result['results']
      # result['results'] is 2D array: [[{result: val1}, {result: val2}]]
      # For single input, we get results[0] which contains all formula results
      {
        success: true,
        results: result['results'][0] || [] # Array of {result: value} hashes
      }
    else
      { success: false, errors: [result] }
    end
  end
end

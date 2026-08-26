# frozen_string_literal: true

class ExpressionEvaluationController < ApiApplicationController
  include ExpressionEvaluationConstants
  include Helpdesk::Utils::LocaleMethods

  before_action :set_locale
  skip_before_action :load_object
  # Skip privilege check to allow requesters and agents to evaluate expressions
  # Authentication is still required (handled by ApiApplicationController)
  skip_before_action :check_privilege
  # Skip CSRF token verification for expression evaluation endpoints
  # Controller is in PRIVATE_API_EXCLUSION_LIST, so authentication is handled differently
  skip_before_action :verify_authenticity_token
  before_action :permit_params, :validate_params, :sanitize_params

  def validate
    # Validate placeholders before processing expression
    placeholder_validation_result = validate_placeholders
    return render_service_errors(placeholder_validation_result[:errors]) unless placeholder_validation_result[:success]
    handle_expression_request(:validate)
  end

  def evaluate
    handle_expression_request(:evaluate)
  end

  def bulk_evaluate
    handle_bulk_expression_request
  end

  private

  def handle_expression_request(action)
    service_params = {
      expr: params[:expr],
      return_type: params[:return_type]
    }
    service_params[:operand_values] = params[:operand_values] if params[:operand_values].present?
    assign_cast_operand_types_to_service_params(service_params)
    if action == :validate && operand_types_explicit_in_options?
      # Refer ADR-1 for more details.
      operand_data_types = ::EvalservOperandDataTypesBuilder.call(expr: params[:expr], options: params[:options])
      service_params[:operand_data_types] = operand_data_types if operand_data_types.present?
    end

    result = ::ExpressionEvaluationService.call(
      action: action,
      params: service_params
    )

    render_response(result, action)
  end

  def assign_cast_operand_types_to_service_params(service_params)
    # When operand types are explicit (field_details.type present), disable casting so Evalserv uses strict types.
    service_params[:cast_operand_types] = false if operand_types_explicit_in_options?
  end

  def operand_types_explicit_in_options?
    opts = params[:options]
    return false if opts.blank?

    opts.dig(:field_details, :type).present?
  end

  def handle_bulk_expression_request
    service_params = {
      formulas: params[:formulas],
      operand_values: params[:operand_values] || {}
    }

    result = ::ExpressionEvaluationService.call(
      action: :bulk_evaluate,
      params: service_params
    )

    render_bulk_response(result)
  end

  def render_response(result, action = nil)
    if result[:success]
      response_data = (action == :evaluate) ? result[:response] : result
      # Round decimal results to 2 decimal places for evaluate action
      response_data = round_decimal_result(response_data, params[:return_type].to_s) if action == :evaluate
      # Truncate text results to 255 characters (same as custom_text field limit)
      response_data = truncate_text_result(response_data, params[:return_type].to_s) if action == :evaluate
      return render_data(response_data)
    end
    if suppress_errors?
      render_data({ result: nil })
    else
      render_service_errors(result[:errors])
    end
  end

  def render_bulk_response(result)
    if result[:success]
      # Transform error entries to {result: nil} format when suppress_errors is enabled
      # This keeps the service layer unchanged for backend use cases
      transformed_results = result[:results].map.with_index do |entry, index|
        if entry.is_a?(Hash) && entry.key?('error')
          suppress_errors? ? { 'result' => nil } : entry
        else
          # Round decimal results to 2 decimal places
          return_type = params[:formulas][index][:return_type].to_s rescue nil
          entry = round_decimal_result(entry, return_type)
          # Truncate text results to 255 characters (same as custom_text field limit)
          truncate_text_result(entry, return_type)
        end
      end

      render_data({ results: transformed_results })
    else
      # Handle service-level errors (rate limiting, internal errors, etc.)
      if suppress_errors?
        # Return nil results when suppress_errors is true (consistent with single evaluate)
        render_data({ results: nil })
      else
        render_service_errors(result[:errors])
      end
    end
  end

  def suppress_errors?
    params[:suppress_errors].eql?('true')
  end

  # Rounds decimal formula field results to 2 decimal places (UI supports max 2 decimal places)
  # @param result_hash [Hash] Hash containing 'result' key with the computed value
  # @param return_type [String] The return type of the formula ('decimal', 'number', 'text', etc.)
  # @return [Hash] Hash with rounded result if decimal type, otherwise unchanged
  def round_decimal_result(result_hash, return_type)
    return result_hash unless return_type == 'decimal'

    result_value = result_hash['result'] || result_hash[:result]
    return result_hash unless result_value.is_a?(Numeric)

    result_hash.merge('result' => result_value.round(2))
  end

  # Truncates text formula field results to 255 characters (same as custom_text field limit)
  # @param result_hash [Hash] Hash containing 'result' key with the computed value
  # @param return_type [String] The return type of the formula ('text', 'decimal', etc.)
  # @return [Hash] Hash with truncated result if text type, otherwise unchanged
  def truncate_text_result(result_hash, return_type)
    return result_hash unless return_type == 'text'

    result_value = result_hash['result'] || result_hash[:result]
    return result_hash unless result_value.is_a?(String)

    result_hash.merge('result' => result_value[0...255])
  end

  def permit_params
    const_name = "ALLOWED_#{action_name.upcase}_PARAMS"
    permitted_params = ExpressionEvaluationConstants.const_get(const_name)
    params[cname].permit(*permitted_params, *ApiConstants::DEFAULT_INDEX_FIELDS)
  end

  def validate_params
    validation = ExpressionEvaluationValidation.new(params[cname])
    render_custom_errors validation, true unless validation.valid?(action_name.to_sym)
  end

  def render_service_errors(service_errors)
    @errors = service_errors.map do |error|
      error = error.with_indifferent_access
      field = error['field'] || 'expr'
      BadRequestError.new(field, error['message'], code: error['code'], meta: error['meta'])
    end
    render '/bad_request_error', status: :bad_request
  end

  def validate_placeholders
    return { success: true, errors: [] } if params[:options].blank?

    ::ExpressionPlaceholderValidationService.call(
      expr: params[:expr],
      options: params[:options]
    )
  end
end

# frozen_string_literal: true

class ChangeRiskManagementController < ApiApplicationController
  include Change::RiskManagement::Constants

  skip_before_action :load_object, only: [:filter_component_source_data]
  skip_before_action :check_privilege, only: [:filter_component_source_data]
  before_action :requires_feature
  before_action :validate_request_params, only: [:filter_component_source_data]

  around_replica_for(actions: %i[filter_component_source_data])

  def filter_component_source_data
    move_to_cname
    service.call ? render_data(service.response) : render_service_error
  end

  private

  def move_to_cname
    params[cname] = { modules: sanitized_modules, context_type: sanitized_context_type }
  end

  def sanitized_modules
    return [CHANGE] if params[:modules].blank?

    Array(params[:modules]).select { |mod| SUPPORTED_MODULES.include?(mod) }
  end

  def sanitized_context_type
    return DEFAULT_CONTEXT_TYPE if params[:context_type].blank?

    SUPPORTED_CONTEXT_TYPES.include?(params[:context_type]) ? params[:context_type] : DEFAULT_CONTEXT_TYPE
  end

  def cname
    :change_risk_management
  end

  def service
    @service ||= Change::RiskManagement::FilterComponentSourceData.new(
      item: nil, params: params[cname], options: { validator: validator_for_action, delegator: nil }
    )
  end

  def validator_for_action
    Change::RiskManagement::FilterComponentValidation.new(params[cname])
  end

  def render_data(data)
    @response_data = data
    render '/response'
  end

  def render_service_error
    service.response.respond_to?(:errors) ? render_custom_errors(service.response) : render_request_error(:internal_error, 500)
  end

  def requires_feature
    render_request_error(:access_denied, 403) unless current_account.itil_enabled?
  end

  def validate_request_params
    validate_modules_param
    validate_context_type_param unless performed?
  end

  def validate_modules_param
    return if params[:modules].blank?

    invalid_modules = Array(params[:modules]).reject { |mod| SUPPORTED_MODULES.include?(mod) }
    render_errors({ modules: { message: :not_included, code: :invalid_value, list: SUPPORTED_MODULES.join(', ') } }) if invalid_modules.any?
  end

  def validate_context_type_param
    return if params[:context_type].blank? || SUPPORTED_CONTEXT_TYPES.include?(params[:context_type])

    render_errors({ context_type: { message: :not_included, code: :invalid_value, list: SUPPORTED_CONTEXT_TYPES.join(', ') } })
  end

  def admin_module
    true
  end
end

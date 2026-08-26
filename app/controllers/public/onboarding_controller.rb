class Public::OnboardingController < ApplicationController
	layout false
	include JwtUtil
	include SupportOnboardingControllerMethods
	include Support::EmployeeOnboardingHelper
	include Admin::BusinessRulesHelper
	include BusinessRules::ExecControllerMethods
	helper Public::EmployeeOnboardingHelper
	helper_method :service_request_business_rules_options
	before_action :require_feature
	skip_before_action :check_privilege
	before_action :decode_token, :load_request, only: [:get_details, :submit_response, :fetch_catalog_item_fields]
	before_action :check_link_validity, only: [:get_details, :fetch_catalog_item_fields]
	before_action :redirect_for_inactive_actor, only: [:get_details], unless: -> { onboarding_form.active_actor_ids.include?(@actor_id) }
	before_action :parse_params, only: [:submit_response]
	before_action :set_account_addl_settings, :load_currency, only: [:get_details]
	before_action :run_br_validation, only: [:submit_response]
	
	def get_details
		load_form
		load_request_details(@actor_id) if @onboarding_request.form_filled?(@actor_id)
		construct_initiator_hash
		initialize_business_rules
		render_with('form', 'init')
	end
 
	def submit_response
		# Even when there are no fields or items, params[:actor_data_attributes] will have the form: "{\"field_data\":[],\"item_data\":{}}"
		if !@onboarding_request.form_filled?(@actor_id) && validate_params(@actor_data_attributes) && @onboarding_request.set_actor_resp_status(@actor_id)
			render_with('form_message','success')
      	else 
			render_with('form_message')
    	end
  	end
	private
	def require_feature
		render_with('form_message') unless current_account.features_included?(:employee_onboarding) &&
											current_account.emp_onboarding_enabled?
	end

	def decode_token
	    payload = decode_jwt_token(params[:token])
	    render_404 and return unless payload
	    @ob_id, @actor_id, @delegatee_id = payload[0][0], payload[0][1].to_i, payload[0][2]
	    @actor = ACTORS_BY_KEY[@actor_id]
	end

  	def check_link_validity
  		if @onboarding_request.cancelled?
			render_with('form_message')
		elsif !can_view_form?
			render partial: "public/approvals/token_expired", locals: {reason: 'no_permission'}
    end
  	end

	def can_view_form?
		@delegatee_id.blank? || @delegatee_id.eql?(@onboarding_request.delegatee_id(@actor_id))
	end

  def render_with(template, status = 'error')
  	partial, layout = ["_new_common_onboarding_#{template}", "onboarding/_public_onboarding"]
  	render template: "public/employee_onboarding/#{partial}", layout: layout, locals: { token_status: status }
  end

  	def set_account_addl_settings
  		@account_additional_settings ||= current_account.account_additional_settings_from_cache
  	end

  def initialize_business_rules
  	return unless @items.present?

    init_service_request_business_rules(
      :new_form,
      :requester,
      context: :employee_onboarding, item_ids: @items.map { |item| item[:id] }
    )
  end

  def run_br_validation
    return if business_rules_params[:requested_item_values].blank?

    validate_business_rules(
      :requester,
      :new_form,
      business_rules_params,
      nil,
      current_account.service_requests.new,
      false,
      nil,
      {context: :employee_onboarding}
    )
  end

  def render_business_rule_error
    respond_to do |format|
      format.html do
        if (@action || @_action_name.to_sym) == :submit_response
          render_with('form_message')
        end
      end
      format.json { render json: {failure: true, errors: @br_object.errors.full_messages, business_rule_errors: @br_err_msg}, status: :unprocessable_entity }
    end
  end

  def redirect_for_inactive_actor
	if @onboarding_request.form_filled?(@actor_id)
		render_with('form_message', 'success')
	else
		render_with('form_message')
	end
  end
end


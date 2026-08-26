# frozen_string_literal: true

module RiskProfiles
  class RiskProfilesController < ApplicationController
    # Default create builds @item from params; we use CreateService instead (before_build_object is a no-op on the API base).
    skip_before_action :build_object, only: [:create]
    before_action :ensure_itil_workspace
    before_action :validate_params, only: [:create, :update, :save_draft, :activate_profile, :destroy]

    def index
      risk_profiles = ::RiskProfiles::RiskProfiles::IndexService.new(workspace: workspace, params: params).call
      total_entries = risk_profiles.size
      risk_profiles = paginate_items(risk_profiles)
      render_response(true, item: risk_profiles, options: { view: :index, root: controller_name, meta: {total_entries: total_entries} })
    end

    def show
      service = ::RiskProfiles::RiskProfiles::ShowService.new(risk_profile: @risk_profile)
      risk_profile = service.call[:risk_profile]
      policies_by_profile = ::Policy::Policies::FetchAssociatedPoliciesService.new(
        policy_attribute: 'action_data',
        risk_profile_ids: [risk_profile.id],
        status: :published,
        only_count_flag: true
      ).call
      risk_profile.associated_policy_count = (policies_by_profile[risk_profile.id] || {}).fetch(:count, 0)
      render_response(true, item: risk_profile, options: { view: :show, meta: service.meta })
    end

    def create
      result = ::RiskProfiles::RiskProfiles::CreateService.new(workspace: workspace, delegator: @delegator).call
      render_response(result[:success], item: result[:risk_profile], error_obj: result, status: 201)
    end

    def update
      result = ::RiskProfiles::RiskProfiles::UpdateService.new(risk_profile: @risk_profile, delegator: @delegator).call
      render_response(result[:success], item: result[:risk_profile], error_obj: result)
    end

    def destroy
      result = ::RiskProfiles::RiskProfiles::DestroyService.new(risk_profile: @risk_profile, delegator: @delegator).call
      if result[:success]
        head :ok
      else
        render_errors(result[:errors])
      end
    end

    def save_draft
      result = ::RiskProfiles::RiskProfiles::SaveDraftService.new(risk_profile: @risk_profile, delegator: @delegator).call
      render_response(result[:success], item: result[:risk_profile], error_obj: result)
    end

    def activate_profile
      result = ::RiskProfiles::RiskProfiles::ActivateService.new(risk_profile: @risk_profile, delegator: @delegator).call
      render_response(result[:success], item: result[:risk_profile], error_obj: result)
    end

    def fetch_associated_policies
      policies_by_profile = ::Policy::Policies::FetchAssociatedPoliciesService.new(policy_attribute: 'action_data',
        risk_profile_ids: [@risk_profile.id],
        status: :published,
        only_count_flag: false
      ).call
      policies = policies_by_profile[@risk_profile.id]&.dig(:policy_details) || []
      total_entries = policies.size
      policies = paginate_items(policies)
      render_data({ policies: policies, meta: { total_entries: total_entries } }, status: :ok)
    end

    private

    def ensure_itil_workspace
      return if workspace.itil_enabled?
      access_denied
    end

    def render_response(success, status: 200, item: nil, error_obj: nil, options: {})
      if success
        render_view(RiskProfileBlueprint, item, status, { view: :detailed, root: cname }.merge(options))
      else
        render_errors(error_obj[:errors])
      end
    end

    def admin_module
      true
    end

    def validate_filter_params
      params.delete(:risk_profile)
      super(%w[workspace_id module_type status order_by order_type search_term page per_page risk_profile_type active sort_by order])
    end

    def validate_params
      @delegator = RiskProfileDelegator.new(action_name: action_name, permitted_params: extract_params(params), workspace: workspace, cname: cname, account_id: current_account.id)
      @validator = RiskProfileValidation.new(@delegator.permitted_params)
      render_errors(@validator.errors) && return unless @validator.valid?(action_name.to_sym)
    end

    DEEP_HASH_PARAMS = %i[config score_conditions].freeze
    def extract_params(params)
      return {} if params[:risk_profile].blank?
      permitted = params[:risk_profile].permit(:name, :description, :status, :module_type, config: {}, score_conditions: {})
      DEEP_HASH_PARAMS.each do |key|
        next if params[:risk_profile][key].blank?
        value = params[:risk_profile][key]
        # permitted[key] = value.respond_to?(:permit!) ? value.permit! : value
        permitted[key] = value
      end
      permitted[:name] = permitted[:name].to_s.strip
      permitted[:description] = permitted[:description].to_s.strip
      permitted.to_h.with_indifferent_access
    end

    def scoper
      workspace.change_risk_profiles
    end

    def load_object(items = scoper)
      @risk_profile = items.find_by(id: params[:risk_profile_id] || params[:id])
      render_errors({ message: 'Risk Profile Not Found' }, { code: :not_found }) unless @risk_profile
    end

    def workspace
      current_workspace || current_context
    end
  end
end

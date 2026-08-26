# frozen_string_literal: true
module Itil
  class ApiApprovalChainsController < ApiApplicationController
    include ::Approval::ApprovalsControllerConcerns

    before_action :sanitize_params, only: [:update], unless: :private_api?

    def index
      result = ::ApprovalChain::Service.call(parent_obj: @item, options: {client_type: client_type, view: :private_index }, action: :list_approval_chains)
      render_data(result.response, status: result.code)
    end

    def update
      view_type = private_api? ? :private_show : :public_show
      result = ::ApprovalChain::Service.call(params: params, parent_obj: @item, options: { client_type: client_type, view: view_type}, action: :update_approval_chain)
      render_data(result.response, status: result.code)
    end

    private

    def accessible_permit_keys
      private_api? ? %w(type) : %w(rule)
    end

    def check_privilege
      return if bypass_permission?
      super
    end

    def validate_params
      approval_chain_validation = Itil::ApprovalChainValidation.new(params)
      render_custom_errors(approval_chain_validation, true) and return unless approval_chain_validation.valid?
    end

    def client_type
      private_api? ? :private : :public
    end

    def sanitize_params
      params[:type] = params.delete(:rule)
    end

    def bypass_permission?
      return @bypass_permission if defined?(@bypass_permission)
      @bypass_permission = (action_name == 'index' && is_native_mobile?)
    end
  end
end

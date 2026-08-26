# frozen_string_literal: true
module Itil
  class ApiApprovalGroupsController < ApiApplicationController
    include ::Approval::ApprovalsControllerConcerns

    before_action :sanitize_params, only: [:create, :update], unless: :private_api?
    before_action :delegator_validation, only: [:create, :update]
    before_action :check_cancellation_privilege, only: [:update, :cancel]

    def index
      result = ::ApprovalGroup::Service.call(parent_obj: @item, options: { client_type: api_type }, action: :list_approval_sets)
      render_data(result.response, status: result.code)
    end

    def create
      result = ::ApprovalGroup::Service.call(params: create_params, parent_obj: @item, options: { client_type: api_type, view: view_type }, action: :create_approval_set)
      render_data(result.response, status: result.code)
    end

    def update
      result = ::ApprovalGroup::Service.call(params: update_params, parent_obj: @item, options: { client_type: api_type, view: view_type }, action: :update_approval_set)
      render_data(result.response, status: result.code)
    end

    def cancel
      result = ::ApprovalGroup::Service.call(params: params, parent_obj: @item, options: { client_type: api_type, view: view_type }, action: :cancel_approval_set)
      render_data(result.response, status: result.code)
    end

    private

    def validate_params
      approval_groups.each do |approval_group_param|
        approval_group_validation = Itil::ApprovalGroupValidation.new(approval_group_param)
        render_custom_errors(approval_group_validation, true) and return unless approval_group_validation.valid?(action)
      end
    end

    def delegator_validation
      approval_group_delegator = Itil::ApprovalGroupDelegator.new(params: approval_groups)
      render_custom_errors(approval_group_delegator, true) unless approval_group_delegator.valid?
    end

    def sanitize_params
      if params[:approver_ids].present?
        params[cname][:email_content] = email_content if params[:email_content].blank?
        params[cname][:notified_to] = params[cname].delete(:approver_ids)
      end
      params[:status] = params[cname][:status] = params[cname].delete(:approval_status) if params[cname][:approval_status]
    end

    # handling cancel permission separately since cancel is done through update endpoint in public api
    def check_cancellation_privilege
      return if action.eql?(:update) && (params[:status].blank? || !params[:status].eql?(Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:cancelled]))

      render_request_error :access_denied, 403 unless cancel_permission?
    end

    def cancel_permission?
      privilege?("cancel_#{parent_type}_approvals".to_sym, @item)
    end

    def accessible_permit_keys
      "Itil::ApiApprovalGroupsConstants::#{api_type.to_s.upcase}_#{action.to_s.upcase}_FIELDS".constantize
    end

    def approval_groups
      (action.eql?(:create) && private_api?) ? params[cname][:approval_groups] : [params[cname]]
    end

    def create_params
      private_api? ? params[cname] : { approval_groups: [params[cname]] }
    end

    def update_params
      params[cname].merge!(id: params[:id])
    end

    def email_content
      email_notification = @item.workspace.email_notifications.find_by(notification_type: notification_type)
      email_notification.agent_template
    end

    def api_type
      private_api? ? :private : :public
    end

    def view_type
      private_api? ? :private_show : :public_show
    end

    def parent_type
      @item.class.name.demodulize.underscore
    end
  end
end

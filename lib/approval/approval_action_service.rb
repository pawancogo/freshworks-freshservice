# frozen_string_literal: true

module Approval
  class ApprovalActionService < ApplicationService
    attr_accessor :params, :parent_obj, :options, :action

    APPROVAL_ACTION_HANDLER = {
      create_approval: Approval::Handlers::CreateApprovalHandler,
      show_approval: Approval::Handlers::ShowApprovalHandler,
      list_approvals: Approval::Handlers::ListApprovalsHandler,
      update_approval: Approval::Handlers::UpdateApprovalHandler,
      cancel_approval: Approval::Handlers::CancelApprovalHandler,
      filter_multiple_approvals: Approval::Handlers::FilterMultipleApprovalsHandler,
      support_list_approvals: Approval::Handlers::SupportListApprovalsHandler,
      support_detail_approvals: Approval::Handlers::SupportDetailApprovalsHandler,
      view_public_approval: Approval::Handlers::ViewPublicApprovalHandler,
      update_public_approval: Approval::Handlers::UpdatePublicApprovalHandler,
      filter_single_approval: Approval::Handlers::FilterSingleApprovalHandler,
      approvals_count_by_scope: Approval::Handlers::ApprovalsCountByScopeHandler,
      approval_placeholder_data: Approval::Handlers::ApprovalPlaceholderDataHandler,
      send_reminder: Approval::Handlers::SendReminderHandler,
      send_bulk_reminder: Approval::Handlers::SendBulkReminderHandler,
      create_workflow_approvals: Approval::Handlers::Workflow::CreateApprovalsHandler,
      workflow_approvable_status_update: Approval::Handlers::Workflow::ApprovableStatusUpdate,
      merge_user_approvals: Approval::Handlers::MergeUserApprovalsHandler,
      bulk_update_approvals: Approval::Handlers::BulkUpdateApprovalsHandler,
      cancel_requested_approvals: Approval::Handlers::CancelRequestedApprovalsHandler
    }

    def initialize(params: {}, parent_obj: nil, options: {}, action:)
      @params = params
      @parent_obj = parent_obj
      @options = options
      @action = action
    end

    def call
      with_current_user do
        RequestStore[:grpc_client_tracing] = true
        result = APPROVAL_ACTION_HANDLER[action.to_sym].call(params: params, parent_obj: parent_obj, options: options, client: request_client)
        if result.success?
          result.response.deep_symbolize_keys!
          result.response = Approval::Transformers::ResponseTransformer.call(response: result.response, parent_obj: parent_obj, options: options) if options[:view]
        end
        result
      end
    end

    def with_current_user
      current_user_nil = User.current.nil?
      Account.current.system_user_from_cache.make_current if current_user_nil
      yield
    ensure
      # :nocov:
      User.reset_current if current_user_nil
      # :nocov:
    end

    private

    def request_client
      (client_type == :private) ? Approvals::V1::Private::Client : Approvals::V1::Public::Client
    end

    def client_type
      options[:client_type] || :private
    end
  end
end

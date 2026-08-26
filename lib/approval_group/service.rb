# frozen_string_literal: true

module ApprovalGroup
  class Service < ApplicationService
    attr_accessor :params, :parent_obj, :options, :action

    APPROVAL_ACTION_HANDLER = {
      create_approval_set: ApprovalGroup::Handlers::CreateApprovalGroupHandler,
      update_approval_set: ApprovalGroup::Handlers::UpdateApprovalGroupHandler,
      cancel_approval_set: ApprovalGroup::Handlers::CancelApprovalGroupHandler,
      list_approval_sets: ApprovalGroup::Handlers::ListApprovalGroupsHandler,
      bulk_update_approvals_set: ApprovalGroup::Handlers::BulkUpdateApprovalsSetHandler,
      create_workflow_approval_groups: ApprovalGroup::Handlers::CreateWorkflowApprovalGroupsHandler
    }

    def initialize(params: {}, parent_obj: nil, options: {}, action:)
      @params = params
      @parent_obj = parent_obj
      @options = options
      @action = action
    end

    # Once workflow resumes from approval event, API call will be made to clear wf_event_id of approval sets. If the API is consumed without user context 401 error is returned from Approval service
    #  Hence, wrapped the call with System user context if User.current is nil
    def call
      with_current_user do
        result = APPROVAL_ACTION_HANDLER[action.to_sym].call(params: params, parent_obj: parent_obj, options: options, client: request_client)
        if result.success?
          result.response.deep_symbolize_keys!
          result.response = ApprovalGroup::Transformers::ResponseTransformer.call(response: result.response, parent_obj: parent_obj, options: options) if options[:view]
        end
        result
      end
    end

    # :nocov:
    def with_current_user
      current_user_nil = User.current.nil?
      Account.current.system_user_from_cache.make_current if current_user_nil
      yield
    ensure
      User.reset_current if current_user_nil
    end
    # :nocov:

    private

    def request_client
      (client_type == :private) ? ApprovalSets::V2::Private::Client : ApprovalSets::V2::Public::Client
    end

    def client_type
      options[:client_type] || :private
    end
  end
end

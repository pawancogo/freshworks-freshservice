# frozen_string_literal: true

module ApprovalChain
  class Service < ApplicationService
    attr_accessor :params, :parent_obj, :options, :action

    APPROVAL_ACTION_HANDLER = {
      update_approval_chain: ApprovalChain::Handlers::UpdateApprovalChainHandler,
      list_approval_chains: ApprovalChain::Handlers::ListApprovalChainsHandler,
      cancel_approval_groups: ApprovalChain::Handlers::CancelApprovalGroupsHandler
    }

    def initialize(params: {}, parent_obj: nil, options: {}, action:)
      @params = params
      @parent_obj = parent_obj
      @options = options
      @action = action
    end

    def call
      result = APPROVAL_ACTION_HANDLER[action.to_sym].call(params: params, parent_obj: parent_obj, options: options, client: request_client)
      if result.success?
        result.response.deep_symbolize_keys!
        result.response = ::ApprovalChain::Transformers::ResponseTransformer.call(response: result.response, parent_obj: parent_obj, options: options)
      end
      result
    end

    private

    def request_client
      (client_type == :private) ? ApprovalChains::V2::Private::Client : ApprovalChains::V2::Public::Client
    end

    def client_type
      options[:client_type] || :private
    end
  end
end

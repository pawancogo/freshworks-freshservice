# frozen_string_literal: true

module Policy
  module Policies
    class SaveDraftService
      attr_reader :item, :params, :contract, :workspace, :response, :error

      def initialize(item:, params:, contract:, workspace:)
        @item = item
        @params = params
        @contract = contract
        @workspace = workspace
        @response = nil
        @error = nil
      end

      def success?
        error.nil?
      end

      def call
        if item.draft?
          update_existing_draft
        else
          save_as_draft_for_published
        end
      end

      private

      def update_existing_draft
        call_update_service(item, :draft_update, exclude_ids: [item.published_policy_id].compact)
      end

      def save_as_draft_for_published
        existing_draft = item.draft_policy
        if existing_draft
          call_update_service(existing_draft, :draft_update, exclude_ids: [item.id])
        else
          call_update_service(build_draft, :draft_create, exclude_ids: [item.id])
        end
      end

      def build_draft
        contract.policy_model_class.new(
          module_type: item.module_type,
          policy_type: item.policy_type,
          status: :draft,
          active: false,
          position: nil,
          workspace_id: item.workspace_id,
          account_id: Account.current.id,
          published_policy_id: item.id,
          created_by: User.current.id,
          updated_by: User.current.id
        )
      end

      def call_update_service(target, action, exclude_ids: [])
        delegator = contract.delegator_for(target, action: action, workspace: workspace, params: params)
        delegator.exclude_ids = exclude_ids
        service = ::Policy::Policies::UpdateService.new(
          item: target,
          params: params,
          contract: contract,
          options: {
            validator: contract.validator_for(params),
            delegator: delegator,
            workspace: workspace
          }
        )
        result = service.call
        @response = service.response
        @error = true unless result
        result
      end
    end
  end
end

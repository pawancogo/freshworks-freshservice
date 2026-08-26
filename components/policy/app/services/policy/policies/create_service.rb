# frozen_string_literal: true

module Policy
  module Policies
    class CreateService < BaseService
      def initialize(item: nil, params:, contract:, options: {})
        @item = item || contract.build_policy(params, options[:workspace])
        super(item: @item, params: params, contract: contract, options: options)
      end

      def call
        before_validation
        return false if invalid_params?

        assign_attributes
        prepare_draft if draft?
        rebuild_delegator
        return false if invalid_db_data?

        save_item
      end

      private

      def action
        draft? ? :draft_create : :create
      end

      def draft?
        params[:save_as_draft].to_s == 'true'
      end

      def prepare_draft
        item.status = :draft
        item.active = false
      end

      def rebuild_delegator
        @delegator = contract.delegator_for(
          item,
          action: action,
          workspace: @workspace,
          params: params
        )
      end

      def save_item
        if item.save
          success(response: item)
        else
          failure(response: item)
          false
        end
      end
    end
  end
end

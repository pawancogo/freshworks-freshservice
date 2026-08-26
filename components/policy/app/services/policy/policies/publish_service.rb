# frozen_string_literal: true

module Policy
  module Policies
    class PublishService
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
        sanitize_params
        if item.published?
          publish_update
        elsif item.published_policy.present?
          promote_draft_to_parent
        else
          promote_standalone_draft
        end
      end

      private

      def sanitize_params
        params[:name] = RailsFullSanitizer.sanitize(params[:name]&.strip) if params.include?(:name)
        params[:description] = RailsFullSanitizer.sanitize(params[:description]&.strip) if params.include?(:description)
      end

      def publish_update
        call_update_service(item, params, contract, workspace)
      end

      def promote_draft_to_parent
        parent = item.published_policy
        params[:active] = true
        ActiveRecord::Base.transaction do
          result = call_update_service(parent, params, contract, workspace, exclude_ids: [item.id])
          raise ActiveRecord::Rollback unless result
          item.destroy!
        end
        success?
      end

      def promote_standalone_draft
        item.class.transaction do
          max_pos = contract.scoper(workspace).active.lock.maximum(:position).to_i
          item.assign_attributes(status: :published, active: true, position: max_pos + 1)
          call_update_service(item, params, contract, workspace)
        end
      end

      def call_update_service(target, target_params, target_contract, target_workspace, exclude_ids: [])
        delegator = target_contract.delegator_for(target, action: :update, workspace: target_workspace, params: target_params)
        delegator.exclude_ids = exclude_ids if exclude_ids.any?
        service = ::Policy::Policies::UpdateService.new(
          item: target,
          params: target_params,
          contract: target_contract,
          options: {
            validator: target_contract.validator_for(target_params),
            delegator: delegator,
            workspace: target_workspace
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

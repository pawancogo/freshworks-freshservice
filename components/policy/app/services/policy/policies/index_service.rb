# frozen_string_literal: true

module Policy
  module Policies
    class IndexService
      DEFAULT_ORDER = { created_at: :desc }.freeze

      attr_reader :workspace, :params, :contract, :response, :error, :compact, :order_by

      def initialize(workspace:, params:, contract:, compact: false, order_by: DEFAULT_ORDER)
        @workspace = workspace
        @params = params
        @contract = contract
        @compact = compact
        @order_by = order_by
        @response = nil
        @error = nil
      end

      def success?
        error.nil?
      end

      def call
        includes = compact ? [:policy_detail] : contract.associated_models
        base_scope = contract.scoper(workspace).not_deleted

        scope = if params[:search_term].present?
          search_with_parent_resolution(base_scope)
        else
          base_scope.standalone
        end

        scope = scope.includes(includes)
        scope = contract.apply_filters(scope, params)
        scope = scope.order(order_by)

        @response = { policies: scope }
        true
      end

      private

      def search_with_parent_resolution(base_scope)
        matched = base_scope.search_by_name(params[:search_term])
        parent_ids = matched.where.not(published_policy_id: nil).pluck(:published_policy_id)
        standalone_ids = matched.standalone.ids
        base_scope.standalone.where(id: standalone_ids + parent_ids)
      end
    end
  end
end

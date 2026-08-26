# frozen_string_literal: true

module Policy
  module Policies
    class ReorderService
      include ApiReorderUtility

      attr_reader :params, :contract, :workspace, :response, :error

      def initialize(params:, contract:, workspace:)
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
        reorder_policies
      end

      private

      def reorder_policies
        compare_and_reorder_with_reordered_items(
          params[:reorderlist],
          params[:initial_items_position],
          params[:reordered_items],
          reorder_scoper
        )
      end

      def reorder_scoper
        contract.scoper(workspace).active
      end
    end
  end
end

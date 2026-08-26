# frozen_string_literal: true
module IntelligentAssignment
  module Policies
    class ReorderPolicies < Base
      include ApiReorderUtility

      attr_reader :item, :params, :scoper

      def initialize(item: nil, params:, options: {})
        @item = item
        @params = params
        @scoper = options[:scoper]
        super(validator: options[:validator], delegator: options[:delegator])
      end

      def call
        return false if invalid_params?
        reorder_policies
      end

      private

      def action
        :reorder_policies
      end

      def reorder_policies
        compare_and_reorder_with_reordered_items(params[:reorderlist], params[:initial_items_position], params[:reordered_items], reorder_scoper)
      end

      def reorder_scoper
        scoper.active
      end
    end
  end
end

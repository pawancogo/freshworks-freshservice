# frozen_string_literal: true
module IntelligentAssignment
  module Policies
    class Toggle < Base
      attr_reader :item, :params, :scoper

      def initialize(item: nil, params:, options: {})
        @item = item
        @params = params
        @scoper = options[:scoper]
        super(validator: options[:validator], delegator: options[:delegator])
      end

      def call
        return false if invalid_params?
        update_toggle
      end

      private

      def action
        :toggle
      end

      def update_toggle
        position = params[:active] ? (scoper.maximum(:position).to_i + 1) : nil
        item.update(active: params[:active], position: position)
      end
    end
  end
end

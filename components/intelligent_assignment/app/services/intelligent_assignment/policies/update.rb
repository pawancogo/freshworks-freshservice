# frozen_string_literal: true
module IntelligentAssignment
  module Policies
    class Update < Base
      attr_reader :item, :params

      def initialize(item: nil, params: , options: {})
        @item = item
        @params = params
        super(validator: options[:validator], delegator: options[:delegator])
      end

      def call
        before_validation
        return false if invalid_params?
        assign_attributes
        return false if invalid_db_data?
        update_item
      end

      private

      def action
        :update
      end

      def update_item
        item.save
      end
    end
  end
end

# frozen_string_literal: true
module IntelligentAssignment
  module Policies
    class Create < Base
      attr_reader :item, :params

      def initialize(item: nil, params:, options: {})
        @item = item
        @params = params
        super(validator: options[:validator], delegator: options[:delegator])
      end

      def call
        before_validation
        return false if invalid?
        assign_attributes
        save_item
      end

      private

      def invalid?
        invalid_params? || invalid_db_data?
      end

      def action
        :create
      end

      def save_item
        item.save
      end
    end
  end
end

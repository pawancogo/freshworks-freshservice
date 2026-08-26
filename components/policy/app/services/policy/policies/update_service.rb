# frozen_string_literal: true

module Policy
  module Policies
    class UpdateService < BaseService
      def initialize(item:, params:, contract:, options: {})
        super(item: item, params: params, contract: contract, options: options)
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
        item.updated_by = User.current&.id

        if item.save
          success(response: item)
        else
          failure(response: item)
        end
      end
    end
  end
end

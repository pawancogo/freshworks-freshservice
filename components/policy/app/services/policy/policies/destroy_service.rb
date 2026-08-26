# frozen_string_literal: true

module Policy
  module Policies
    class DestroyService
      attr_reader :item, :contract, :response, :error

      def initialize(item:, contract:, hard_delete: false)
        @item = item
        @contract = contract
        @hard_delete = hard_delete
        @response = nil
        @error = nil
      end

      def success?
        error.nil?
      end

      def call
        result = @hard_delete ? item.destroy : item.soft_delete!
        if result
          @response = item
          true
        else
          @error = true
          @response = item
          false
        end
      end
    end
  end
end

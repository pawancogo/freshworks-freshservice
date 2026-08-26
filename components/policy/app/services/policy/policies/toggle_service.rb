# frozen_string_literal: true

module Policy
  module Policies
    class ToggleService
      attr_reader :item, :contract, :workspace, :response, :error

      def initialize(item:, contract:, workspace:)
        @item = item
        @contract = contract
        @workspace = workspace
        @response = nil
        @error = nil
      end

      def success?
        error.nil?
      end

      def call
        if item.active?
          deactivate
        else
          activate
        end
      end

      private

      def deactivate
        item.assign_attributes(active: false, position: nil)
        save_item
      end

      def activate
        item.class.transaction do
          max_pos = contract.scoper(workspace).active.lock.maximum(:position).to_i
          item.assign_attributes(active: true, position: max_pos + 1)
          save_item
        end
      end

      def save_item
        if item.save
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

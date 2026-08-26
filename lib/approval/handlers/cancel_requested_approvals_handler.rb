# frozen_string_literal: true

module Approval
  module Handlers
    class CancelRequestedApprovalsHandler < ApplicationService
      attr_accessor :params, :client, :parent_obj
      def initialize(params:, parent_obj: nil, options: {}, client:)
        @params = params
        @client = client
        @parent_obj = parent_obj
      end

      def call
        client.cancel_requested_approvals(request_params)
      end

      private

      def request_params
        {
          id: parent_obj.id,
          type: parent_obj.class.name
        }
      end
    end
  end
end

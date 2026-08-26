# frozen_string_literal: true

module ApprovalGroup
  module Handlers
    class BulkUpdateApprovalsSetHandler < ApplicationService
      attr_accessor :params, :client
      def initialize(params:, parent_obj: nil, options: {}, client:)
        @params = params
        @client = client
      end

      def call
        client.bulk_update_approvals_set(request_params)
      end

      private

      def request_params
        {
          filter_attributes: params[:filter_attributes],
          values_to_update: params[:values_to_update]
        }
      end
    end
  end
end

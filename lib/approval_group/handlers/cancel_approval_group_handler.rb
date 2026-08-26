# frozen_string_literal: true

module ApprovalGroup
  module Handlers
    class CancelApprovalGroupHandler < ApplicationService
      attr_reader :params, :parent_obj, :options, :client

      def initialize(params:, parent_obj:, options: {}, client:)
        @params = params
        @parent_obj = parent_obj
        @options = options
        @client = client
      end

      def call
        client.cancel_approval_set(request_params)
      end

      private

      def request_params
        {}.tap do |req_params|
          req_params[:id] = params[:id].to_i
          req_params[:approvable_info] = approvable_info
        end
      end

      def approvable_info
        {
          id: parent_obj.id,
          type: parent_obj.class.to_s
        }
      end
    end
  end
end

# frozen_string_literal: true

module ApprovalChain
  module Handlers
    class CancelApprovalGroupsHandler < ApplicationService
      attr_accessor :params, :parent_obj, :options, :client
      def initialize(params:, parent_obj:, options: {}, client:)
        @params = params
        @parent_obj = parent_obj
        @options = options
        @client = client
      end

      def call
        client.cancel_approval_groups(request_params)
      end

      private

      def approvable_info_request_params(req_params)
        req_params[:approvable_info] = {
          id: parent_obj.id,
          type: parent_obj.class.to_s,
          display_id: parent_obj.try(:display_id)
        }
      end

      def request_params
        req_params = {}
        approvable_info_request_params(req_params)
        req_params[:id] = params[:id].to_i
        req_params
      end
    end
  end
end

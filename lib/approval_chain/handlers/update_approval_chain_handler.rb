# frozen_string_literal: true

module ApprovalChain
  module Handlers
    class UpdateApprovalChainHandler < ApplicationService
      attr_accessor :params, :parent_obj, :options, :client
      def initialize(params:, parent_obj:, options: {}, client:)
        @params = params
        @parent_obj = parent_obj
        @options = options
        @client = client
      end

      def call
        client.update_approval_chain(request_params)
      end

      private

      def approvable_info_request_params(req_params)
        req_params.merge!(approvable_info: {
          id: parent_obj.id,
          type: parent_obj.class.to_s,
          display_id: parent_obj.try(:display_id)
        })
      end

      def request_params
        req_params = {}
        approvable_info_request_params(req_params)
        req_params.merge!({
          id: params[:id].to_i,
          approval_type: params[:type]
        })
        req_params
      end
    end
  end
end

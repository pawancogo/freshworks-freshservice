# frozen_string_literal: true

module Approval
  module Handlers
    class UpdatePublicApprovalHandler < ApplicationService
      attr_accessor :params, :parent_obj, :options, :client
      def initialize(params:, parent_obj: nil, options: {}, client:)
        @params = params
        @parent_obj = parent_obj
        @options = options
        @client = client
      end

      def call
        client.update_public_approval(request_params)
      end

      private

      def request_params
        {
          token: params[:token].to_s,
          approval_status: params[:approval_status].to_i,
          remark: params[:remark],
          is_delegatee: params[:is_delegatee]
        }
      end
    end
  end
end

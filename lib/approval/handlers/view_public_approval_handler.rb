# frozen_string_literal: true

module Approval
  module Handlers
    class ViewPublicApprovalHandler < ApplicationService
      attr_accessor :params, :parent_obj, :options, :client
      def initialize(params:, parent_obj: nil, options: {}, client:)
        @params = params
        @parent_obj = parent_obj
        @options = options
        @client = client
      end

      def call
        client.view_public_approval(request_params)
      end

      private

      def request_params
        {
          token: params[:token].to_s,
          responded_approvals: params[:responded_approvals].to_s.to_bool
        }
      end
    end
  end
end

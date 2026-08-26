# frozen_string_literal: true
module Approval
  module Handlers
    class ApprovalPlaceholderDataHandler < ApplicationService
      attr_accessor :params, :parent_obj, :options, :client
      def initialize(params:, parent_obj:, options: {}, client:)
        @params = params
        @parent_obj = parent_obj
        @options = options
        @client = client
      end

      def call
        client.approval_placeholder_data(request_params)
      end

      private

      def request_params
        {}.tap do |req_body|
          req_body[:scopes] = params[:scopes]
          req_body[:template_fields] = params[:template_fields] || []
        end
      end
    end
  end
end

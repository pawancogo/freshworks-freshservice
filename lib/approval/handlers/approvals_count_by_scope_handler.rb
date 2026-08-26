# frozen_string_literal: true

module Approval
  module Handlers
    class ApprovalsCountByScopeHandler < ApplicationService
      include Approval::HandlerHelper

      attr_accessor :params, :parent_obj, :options, :client
      def initialize(params:, parent_obj:, options: {}, client:)
        @params = params
        @parent_obj = parent_obj
        @options = options
        @client = client
      end

      def call
        client.approvals_count_by_scope(request_params)
      end

      private

      def request_params
        {}.tap do |req_body|
          req_body[:scopes] = params[:scopes]
        end
      end
    end
  end
end

# frozen_string_literal: true
module Approval
  module Handlers
    class FilterSingleApprovalHandler < ApplicationService
      attr_accessor :params, :parent_obj, :options, :client
      def initialize(params:, parent_obj:, options: {}, client:)
        @params = params
        @parent_obj = parent_obj
        @options = options
        @client = client
      end

      def call
        client.filter_single_approval(request_params)
      end

      private

      def request_params
        {}.tap do |req_body|
          req_body[:include_fields] = options[:include_fields] || []
          req_body[:scopes] = params[:scopes]
        end
      end
    end
  end
end

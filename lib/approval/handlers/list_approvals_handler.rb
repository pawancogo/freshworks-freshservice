# frozen_string_literal: true

module Approval
  module Handlers
    class ListApprovalsHandler < ApplicationService
      include Approval::HandlerHelper

      attr_accessor :params, :parent_obj, :options, :client
      def initialize(params:, parent_obj:, options: {}, client:)
        @params = params
        @parent_obj = parent_obj
        @options = options
        @client = client
      end

      def call
        client.list_approvals(request_params)
      end

      private

      def request_params
        {
          approvable_info: {
            id: parent_obj.id,
            type: parent_type,
            has_approvable_access: approvable_access?
          }
        }
      end
    end
  end
end

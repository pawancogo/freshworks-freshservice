# frozen_string_literal: true
module Approval
  module Handlers
    class SupportDetailApprovalsHandler < ApplicationService
      include Approval::HandlerHelper

      attr_accessor :params, :parent_obj, :options, :client

      def initialize(params:, parent_obj:, options: {}, client:)
        @params = params
        @options = options
        @client = client
        @parent_obj = parent_obj
      end

      def call
        client.support_detail_approvals(request_params)
      end

      private

      def request_params
        {
          approvable_info: {
            id: parent_obj.id,
            type: parent_type
          }
        }
      end
    end
  end
end

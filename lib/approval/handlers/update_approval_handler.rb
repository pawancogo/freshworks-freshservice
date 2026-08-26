# frozen_string_literal: true

module Approval
  module Handlers
    class UpdateApprovalHandler < ApplicationService
      attr_accessor :params, :parent_obj, :options, :client
      def initialize(params:, parent_obj:, options: {}, client:)
        @params = params
        @parent_obj = parent_obj
        @options = options
        @client = client
      end

      def call
        # PIR check to be removed once parallel approvals are enabled for all accounts
        (Account.current.parallel_approvals? || parent_obj.is_a?(Helpdesk::PostIncidentReport)) ? client.update_approval_v2(request_params) : client.update_approval(request_params)
      end

      private

      def request_params
        {
          id: params[:id].to_i,
          approval_status: params[:approval_status],
          remark: params[:remark]
        }
      end
    end
  end
end

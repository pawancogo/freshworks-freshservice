# frozen_string_literal: true

module Approval
  module Handlers
    class CancelApprovalHandler < ApplicationService
      include Approval::HandlerHelper

      attr_accessor :params, :parent_obj, :options, :client
      def initialize(params:, parent_obj:, options: {}, client:)
        @params = params
        @parent_obj = parent_obj
        @options = options
        @client = client
      end

      def call
        # PIR check to be removed once parallel approvals are enabled for all accounts
        ((Account.current.parallel_approvals? && options[:private]) || parent_obj.is_a?(Helpdesk::PostIncidentReport)) ? client.cancel_approval_v2(request_params) : client.cancel_approval(request_params)      end

      private

      def request_params
        {
          id: params[:id].to_i,
          approvable_info: {
            id: parent_obj.id,
            type: parent_obj.class.to_s,
            has_approvable_access: approvable_access?
          },
          cancellation_privilege_present: cancellation_privilege_present?
        }
      end
    end
  end
end

# frozen_string_literal: true

module ApprovalGroup
  module Handlers
    class BulkCreationHandler < ApplicationService
      def initialize(act_on:, workflow_approval_info:, callback_details:, wf_jid:)
        @act_on = act_on
        @workflow_approval_info = workflow_approval_info
        @callback_details = callback_details
        @wf_jid = wf_jid
      end

      def call
        User.reset_current
        result = ApprovalGroup::Service.call(params: create_params, parent_obj: @act_on, action: :create_workflow_approval_groups)
        unless result.success?
          Rails.logger.error("Error while creating approval groups in bulk for account_id: #{Account.current.id} error: #{result.inspect}")
          ::Workflow::Exceptions::ExceptionHandler.new(:Approval).handle_grpc_failure(result)
        end
        result
      end

      private

      def create_params
        args = @workflow_approval_info
        args[:wf_jid] = @wf_jid
        args[:callback_details] = @callback_details
        args
      end
    end
  end
end

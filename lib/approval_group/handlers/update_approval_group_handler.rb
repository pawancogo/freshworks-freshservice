# frozen_string_literal: true

module ApprovalGroup
  module Handlers
    class UpdateApprovalGroupHandler < ApplicationService
      attr_reader :params, :parent_obj, :options, :client

      def initialize(params:, parent_obj:, options: {}, client:)
        @params = params
        @parent_obj = parent_obj
        @options = options
        @client = client
      end

      def call
        client.update_approval_set(request_params)
      end

      private

      def request_params
        {}.tap do |req_params|
          req_params[:approvable_info] = approvable_info
          req_params[:id] = params[:id].to_i
          if params[:status]
            req_params[:status] = params[:status]
            return req_params
          end
          req_params[:name] = params[:name] if params[:name]
          req_params[:email_content] = params[:email_content] if params[:email_content]
          req_params[:approval_type] = params[:approval_type] if params[:approval_type]
          req_params[:member_ids] = valid_member_ids if params[:notified_to].present?
          req_params[:delegatee_mapping] = delegatee_mapping if valid_member_ids.present?
          req_params[:wf_event_id] = params[:wf_event_id] if params.key?(:wf_event_id)
          req_params[:wf_jid] = params[:wf_jid] if params.key?(:wf_jid)
        end
      end

      def approvable_info
        {
          id: parent_obj.id,
          type: parent_obj.class.to_s
        }
      end

      def delegatee_mapping
        valid_member_ids.index_with { |id| Itil::Delegation.current_delegation(id).try(:delegatee_id) }
      end

      def valid_member_ids
        @valid_members_ids ||= Account.current.users.where(id: params[:notified_to]).ids
      end
    end
  end
end

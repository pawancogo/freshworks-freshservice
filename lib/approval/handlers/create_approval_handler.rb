# frozen_string_literal: true

module Approval
  module Handlers
    class CreateApprovalHandler < ApplicationService
      attr_accessor :params, :parent_obj, :options, :client, :members
      def initialize(params:, parent_obj:, options: {}, client:)
        @params = params
        @parent_obj = parent_obj
        @options = options
        @client = client
      end

      def call
        response = client.create_approval(request_params)
        if parent_obj.class.name.eql?('Itil::Change') && parent_obj.owner && response.success?
          Itil::Notifier.send_with_sidekiq(:notify_change_agent_on_cab_submit,
                                           EmailNotification::SUBMIT_CHANGE_TO_CAB, parent_obj, members.map(&:name))
        end
        response
      end

      private

      def request_params
        {
          member_ids: valid_member_ids,
          user_id: User.current.id,
          delegatee_mapping: delegatee_mapping,
          approval_type: params[:approval_type],
          email_content: params[:email_content],
          approval_group_id: params[:approval_group_id],
          approvable_info: {
            id: parent_obj.id,
            type: parent_obj.class.to_s,
            responder_id: parent_obj.try(:responder_id),
            display_id: parent_obj.try(:display_id),
            workspace_id: parent_obj.try(:workspace_id),
            group_id: parent_obj.try(:group_id),
            status: parent_obj.try(:status),
            priority: parent_obj.try(:priority)
          }
        }
      end

      def delegatee_mapping
        params[:notified_to].each_with_object({}) do |member_id, mapping_hash|
          mapping_hash[member_id.to_s] = Itil::Delegation.current_delegation(member_id).try(:delegatee_id)
        end
      end

      def valid_member_ids
        @members = Account.current.users.where(id: params[:notified_to].map(&:to_i))
        @members.ids
      end
    end
  end
end

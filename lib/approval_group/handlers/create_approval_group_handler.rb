# frozen_string_literal: true

module ApprovalGroup
  module Handlers
    class CreateApprovalGroupHandler < ApplicationService
      attr_accessor :params, :parent_obj, :options, :client, :members
      def initialize(params:, parent_obj:, options: {}, client:)
        @params = params
        @parent_obj = parent_obj
        @options = options
        @client = client
      end

      def call
        response = client.create_approval_set(request_params)
        if parent_obj.class.name.eql?('Itil::Change') && parent_obj.owner && response.success?
          Itil::Notifier.send_with_sidekiq(:notify_change_agent_on_cab_submit,
                                           EmailNotification::SUBMIT_CHANGE_TO_CAB, parent_obj, members.map(&:name))
        end
        response
      end

      private

      def request_params
        req_params = { approval_groups: [] }
        approvable_info_request_params(req_params)
        params[:approval_groups].each_with_object([]) do |approval_group|
          member_ids = valid_member_ids(approval_group[:notified_to])
          approval_groups_request_params(approval_group, member_ids, req_params)
        end
        req_params
      end

      def approval_groups_request_params(approval_group, member_ids, req_params)
        req_params[:approval_groups] << {
          name: approval_group[:name],
          member_ids: member_ids,
          user_id: User.current.id,
          delegatee_mapping: delegatee_mapping(member_ids),
          approval_type: approval_group[:approval_type],
          email_content: approval_group[:email_content]
        }
      end

      def approvable_info_request_params(req_params)
        req_params.merge!(approvable_info: {
          id: parent_obj.id,
          type: parent_obj.class.to_s,
          responder_id: parent_obj.try(:responder_id),
          display_id: parent_obj.try(:display_id),
          workspace_id: parent_obj.try(:workspace_id),
          group_id: parent_obj.try(:group_id)
        })
      end

      def delegatee_mapping(member_ids)
        member_ids.each_with_object({}) do |member_id, mapping_hash|
          mapping_hash[member_id.to_s] = Itil::Delegation.current_delegation(member_id).try(:delegatee_id)
        end
      end

      def valid_member_ids(member_ids)
        valid_members = Account.current.users.where(id: member_ids.map(&:to_i))
        @members ||= []
        @members |= valid_members
        valid_members.ids
      end
    end
  end
end

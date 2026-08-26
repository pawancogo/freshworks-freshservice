# frozen_string_literal: true

module ApprovalGroup
  module Handlers
    class CreateWorkflowApprovalGroupsHandler < ApplicationService
      attr_accessor :params, :parent_obj, :client, :act_hash
      def initialize(params:, parent_obj:, client:, options: {})
        @params = params
        @parent_obj = parent_obj
        @client = client
        @all_members = []
      end

      def call
        response = client.create_workflow_approval_sets(request_params)
        return response unless parent_obj.class.name.eql?('Itil::Change') && parent_obj.owner && response.success?

        Itil::Notifier.send_with_sidekiq(:notify_change_agent_on_cab_submit,
                                         EmailNotification::SUBMIT_CHANGE_TO_CAB, parent_obj, @all_members.map(&:name))
        response
      end

      private

      def request_params
        req_params = params.slice(:callback_details, :approval_chain_rule, :wf_jid)
        req_params.merge!({
          approvable_info: approvable_request_params(parent_obj),
          system_changes: {
            actor: {
              type: params[:workflow_type]
            },
            rule: { name: params[:workflow_name] }
          },
          approval_groups: []
        })

        params[:approval_groups].each do |hsh|
          act_hash = hsh[:act_hash]
          req_params[:approval_groups] << approval_group_request_params(hsh, act_hash)
        end
        req_params
      end

      def approvable_request_params(approvable)
        {
          id: approvable.id,
          type: approvable.class.to_s,
          responder_id: approvable.try(:responder_id),
          display_id: approvable.try(:display_id),
          workspace_id: approvable.try(:workspace_id),
          group_id: approvable.try(:group_id),
          onboarding: approvable.try(:onboarding?),
          status: approvable.try(:status),
          priority: approvable.try(:priority)
        }
      end

      def approval_group_request_params(group_param, act_hash)
        {
          member_ids: valid_member_ids(group_param[:member_ids]),
          user_id: group_param[:user_id],
          delegatee_mapping: delegatee_mapping(group_param[:member_ids]),
          approval_type: (act_hash[:approval_type].presence || Approval::Record::Base::APPROVAL_TYPE_ID_BY_KEY[:everyone]).to_i,
          email_body: group_param[:email_body],
          email_subject: group_param[:email_subject],
          default_template: default_template(act_hash),
          email_from: email_from(act_hash),
          auto_approvers: group_param[:auto_approvers] || [],
          wf_event_id: group_param[:wf_event_id],
          additional_data: get_additional_data(group_param[:wf_event_id]),
          name: approval_group_name(act_hash)
        }
      end

      def get_additional_data(wf_event_id)
        Rails.logger.info "[get_additional_data] #{loop_workflow?(wf_event_id)}"
        return {} unless additional_data_condition(wf_event_id)

        subflow_node_id = parent_obj.instance_variable_get(:@subflow_node_id).to_i
        loop_node_id = parent_obj.instance_variable_get(:@loop_node_id).to_i
        current_iteration = parent_obj.instance_variable_get(:@current_iteration)
        total_iteration = parent_obj.instance_variable_get(:@total_iteration)

        workflow_data = {}
        workflow_data[:subflow_node_id] = subflow_node_id if subflow_node_id != 0
        workflow_data[:loop_node_id] = loop_node_id if loop_node_id != 0

        if !current_iteration.nil? && !total_iteration.nil? && total_iteration.to_i != 0
          workflow_data[:current_iteration] = current_iteration.to_i
          workflow_data[:total_iteration] = total_iteration.to_i
        end

        return {} if workflow_data.empty?

        Rails.logger.info "[ADDITIONAL_DATA_CONSTRUCTION] #{workflow_data}"
        { workflow: workflow_data }
      end

      def additional_data_condition(wf_event_id)
        subflow?(wf_event_id) || loop_workflow?(wf_event_id)
      end

      def subflow?(wf_event_id)
        Account.current.er_subflows? &&
        wf_event_id.present? &&
        Workflow::WorkflowEvent.find_by(id: wf_event_id, account_id: Account.current.id).workflow&.subflow? &&
        !parent_obj.instance_variable_get(:@subflow_node_id).to_i.zero?
      end

      def loop_workflow?(wf_event_id)
        Account.current.er_wf_loop_node? && wf_event_id.present? &&
        Workflow::WorkflowEvent.find_by(id: wf_event_id, account_id: Account.current.id).workflow&.loop_block? &&
        !parent_obj.instance_variable_get(:@loop_node_id).to_i.zero? && parent_obj.instance_variable_get(:@current_iteration).present? && parent_obj.instance_variable_get(:@total_iteration).present?
      end

      def email_from(act_hash)
        act_hash[:email_from].nil? ? nil : act_hash[:email_from].to_s
      end

      def default_template(act_hash)
        act_hash[:default_template].nil? ? nil : act_hash[:default_template].to_s
      end

      def approval_group_name(act_hash)
        Account.current.parallel_approvals? ? act_hash[:group_name] : nil
      end

      def delegatee_mapping(member_ids)
        member_ids.each_with_object({}) do |member_id, mapping_hash|
          mapping_hash[member_id.to_s] = Itil::Delegation.current_delegation(member_id).try(:delegatee_id)
        end
      end

      def valid_member_ids(member_ids)
        members = Account.current.users.where(id: member_ids.map(&:to_i))
        @all_members |= members
        members.ids
      end
    end
  end
end

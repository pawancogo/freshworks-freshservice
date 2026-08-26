# frozen_string_literal: true

module Approval
  module Workflow
    class ApprovalGroupCreationHandler < ::Approval::Workflow::ServiceWorkflowApprovalCreationHandler
      include Va::EmailHelperMethods
      def record_workflow_approval_info
        approvers = fetch_approvers_list
        approvers = filter_approvers_based_on_workspace(approvers) if WorkspaceStrategies::Helpers::ServiceCatalog.fetch(:filter_approvers_based_on_workspace?) && approvers.present?
        return notify_approvers_empty if approvers.blank? || Account.current.users.where(id: approvers.flatten.map(&:to_i)).empty?

        if act_on.workflow_approval_info.blank?
          system_changes = fetch_system_changes(act_on, va_action)
          self.class.initialize_workflow_approval_info(act_on: act_on, va_action: va_action, system_changes: system_changes)
        end
        # cleanup on parallel_approvals enablement

        # Placeholders are supported in email_subject and email_body. Resolving it here since Approval group will be created after Ticket/Change is saved (at that point workflow_meta
        # context will not be available because, context will be cleared in after_pass_through method)
        act_on.workflow_approval_info[:approval_groups] << {
          member_ids: approvers,
          wf_event_id: fetch_wf_event_id,
          act_hash: act_hash,
          auto_approvers: @auto_approver_id,
          approval_group_name: act_hash[:group_name],
          email_body: (act_hash[:default_template] == 1) ? substitute_placeholders(act_on, :email_body, act_hash) : nil,
          email_subject: (act_hash[:default_template] == 1) ? substitute_placeholders(act_on, :email_subject, act_hash) : nil
        }
        va_action.external_attr[:rule].set_action_change(:send_approval_mail_to_group, { approval_group_name: act_hash[:group_name] })
      end

      def self.initialize_workflow_approval_info(act_on:, va_action:, system_changes:)
        act_on.approval_meta_info = {
          next_node: va_action.external_attr[:rule].safe_send(:next_node, va_action.external_attr[:action_node].wf_node),
          workflow_id: va_action.external_attr[:rule].workflow_id
        }

        act_on.workflow_approval_info = {
          workflow_name: system_changes.dig(:automation, :name),
          workflow_type: system_changes.dig(:automation, :type),
          approval_groups: []
        }
      end
    end
  end
end

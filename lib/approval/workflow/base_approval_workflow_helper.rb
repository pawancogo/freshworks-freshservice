# frozen_string_literal: true

module Approval
  module Workflow
    class BaseApprovalWorkflowHelper
      include ::Workflow::WorkflowHelperUtil

      def initialize(act_on:, va_action:, act_hash:)
        @act_on = act_on
        @curr_account = Account.current || act_on.account
        @va_action = va_action
        @act_hash = act_hash
        @value = @va_action.value
      end

      attr_accessor :act_on, :curr_account, :va_action, :act_hash, :value
      def send_approval_mail
        approvers = fetch_approvers_list
        validate_approvers_and_create_approvals(approvers)
      end

      def fetch_approvers_list
        approvers = determine_approvers
        return if approvers.nil?

        approvers = fetch_special_approvers(act_on, approvers)
        Rails.logger.info("Send Approval Mail: after fetch_special_approvers : Approvers #{approvers.inspect}") if Account.current.logging_for_approval_workflow?
        return if approvers.blank?
        approvers
      end

      def validate_approvers_and_create_approvals(approvers)
        Rails.logger.info("validate_approvers_and_create_approvals: : Approvers #{approvers.inspect}") if Account.current.logging_for_approval_workflow?
        return notify_approvers_empty if approvers.blank? || Account.current.users.where(id: approvers.flatten.map(&:to_i)).empty?
        create_approvals(act_on: act_on, approvers: approvers, curr_account: curr_account)
      end

      def filter_approvers_based_on_workspace(approvers)
        approvers = Account.current.users.where(id: approvers.flatten.map(&:to_i)).select { |approver| approver.belongs_to_workspace?(act_on.workspace) } rescue return approvers
        approvers.map(&:id)
      end

      def create_approvals(act_on:, approvers:, curr_account:)
        raise NotImplementedError
      end

      def determine_approvers
        if Account.current.er_wf_approval_v2_exec?
          approvers = act_hash.key?(:meta) ? execute_with_v2 : execute_with_v1
        else
          begin
            if act_hash.key?(:meta) && act_hash.key?('V1')
              # Both V1 and V2 exist (Migrated - Shadow Execution)
              Rails.logger.info '[SHADOW_EXECUTION]'
              approvers_with_v2 = execute_with_v2
              @act_hash = act_hash['V1']
              @value = @act_hash[:value]
              approvers = execute_with_v1.uniq
              Rails.logger.info "[APPROVAL_RESOLVE] V1 #{approvers}"
              Rails.logger.info "[APPROVAL_RESOLVE] V2 #{approvers_with_v2}"
              raise ::Workflow::Exceptions::Approval::ApproverMismatch.new('[DATA_MISMATCH]') unless approvers.sort == approvers_with_v2.sort
            elsif act_hash.key?(:meta)
              # Only V2 exists (Migrated and updated via UI)
              approvers = execute_with_v2
            else
              Rails.logger.info "[APPROVAL_DATA_MISMATCH] Account ID: #{Account.current.id} -- Node ID: #{va_action.external_attr[:action_node]&.id}" if Account.current.er_wf_approval_group_ui_migration?
              approvers = execute_with_v1
            end
          rescue ::Workflow::Exceptions::Approval::ApproverMismatch => e
            options_hash = { node_id: va_action.external_attr[:action_node]&.id, v1_data: approvers, v2_data: approvers_with_v2,
                             account_id: Account.current.id }
            Rails.logger.info "INSIDE_TRIGGER_ALERTS-1 #{options_hash}"
            Sherlock::Agent.notice_error(e, custom_params: options_hash)
          end
        end
        approvers
      end

      def execute_with_v1
        Rails.logger.info '[RESOLVING_APPROVALS_USING_V1]'
        Rails.logger.info("Send Approval Mail: Action Hash #{act_hash.inspect} :: Value #{value.inspect}") if Account.current.logging_for_approval_workflow?
        values, terminate = lookup_approver_data(value)
        Rails.logger.info("Send Approval Mail: after lookup_approver_data : Values #{values.inspect} : terminate : #{terminate.inspect}") if Account.current.logging_for_approval_workflow?
        return if terminate
        approvers, _values = filter_approvers(act_on, values)

        approvers
      end

      def execute_with_v2
        return if act_on.is_a?(Helpdesk::Ticket) && !act_on.service_request?

        Rails.logger.info '[RESOLVING_APPROVALS_USING_V2]'
        ::Workflow::ModuleFactory.get_approval_class(act_on).new(act_hash.deep_symbolize_keys, act_on).collect_approver_data
      end

      def lookup_approver_data(value)
        if act_on.is_a?(Helpdesk::Ticket)
          Rails.logger.info("Lookup Approver Data : Value #{value.inspect}") if Account.current.logging_for_approval_workflow?
          values = value.is_a?(String) ? value.split(',') : value
          handle_lookup_data(act_on, values) if lookup_data?(act_on)
          Rails.logger.info("Lookup Approver Data : after handle_lookup_data : Values #{values.inspect}") if Account.current.logging_for_approval_workflow?
          return [values, true] unless act_on.service_request?
          handle_lookup_fields(act_on, values) if service_request_lookup?(act_on)
          Rails.logger.info("Lookup Approver Data : after handle_lookup_fields : Values #{values.inspect}") if Account.current.logging_for_approval_workflow?
        else
          # for change, In workflow, it is a hash with key as cab id
          values = approval_mail_list || []
          handle_lookup_data(act_on, values) if lookup_data?(act_on)
        end
        Rails.logger.info("Lookup Approver Data : after lookup completes : Values #{values.inspect}") if Account.current.logging_for_approval_workflow?
        [values, false]
      end

      def notify_approvers_empty
        Itil::Notifier.send_with_sidekiq(:workflow_failure, act_on, { id: act_on.human_display_id, email: act_on.actual_requester.email }) if act_on.owner
        return unless va_action.external_attr[:rule]
        if Account.current.parallel_approvals?
          va_action.external_attr[:rule].set_action_change(:workflow_approval_group_failed, { approval_group_name: act_hash[:group_name] })
        else
          va_action.external_attr[:rule].set_action_change(:workflow_approval_failed, { req_email: act_on.actual_requester.email })
        end
      end

      def fetch_special_approvers(act_on, approvers)
        Rails.logger.info("Fetch Special Approvers : Approvers #{approvers.inspect}") if Account.current.logging_for_approval_workflow?
        onb_or_offb_request = act_on.onboarding? ? (act_on.onboarding_request || act_on.major_ticket.try(:onboarding_request)) : nil if act_on.is_a?(Helpdesk::Ticket)
        index_of_head = approvers.index(Va::Action::DEPARTMENT_HEAD)
        approvers = get_dept_head(act_on, index_of_head, approvers, onb_or_offb_request) if index_of_head
        index_of_reporting_manager = approvers.index(Va::Action::REPORTING_MANAGER)
        approvers = get_reporting_manager(act_on, index_of_reporting_manager, approvers, onb_or_offb_request) if index_of_reporting_manager
        # Send Approval mail action for Impacted Services in Change
        if act_on.is_a?(Itil::Change) && approvers.index(Va::Action::IMPACTED_SERVICES_OWNERS)
          approvers.delete(Va::Action::IMPACTED_SERVICES_OWNERS)
          get_impacted_services_owner(act_on, approvers)
        end
        Rails.logger.info("Fetch Special Approvers : Final Approvers #{approvers.inspect}") if Account.current.logging_for_approval_workflow?
        approvers
      end

      def filter_approvers(act_on, values)
        raise NotImplementedError
      end
    end
  end
end

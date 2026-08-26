# frozen_string_literal: true

module Approval
  module Workflow
    class ServiceWorkflowApprovalCreationHandler < ::Approval::Workflow::BaseApprovalWorkflowHelper
      def filter_approvers(act_on, values)
        Rails.logger.info("Filter Approvers : before map and compact : values #{values.inspect}") if Account.current.logging_for_approval_workflow?
        approvers = Array(values).filter_map { |item| item.to_i if item.to_s.match?(/^[-+]?\d+$/) }
        result = [approvers, values]
        Rails.logger.info("Filter Approvers : after map and compact : values #{values.inspect} : result : #{result.inspect}") if Account.current.logging_for_approval_workflow?
        result
      end

      def create_approvals(act_on:, approvers:, curr_account:)
        workflow_id = va_action.external_attr[:rule].try(:workflow_id) if va_action.external_attr[:rule]
        log_approval_creation_info(act_on, curr_account, workflow_id)
        begin
          wf_event_id = fetch_wf_event_id
          auto_approvers = get_auto_approvers
          User.reset_current
          user_id = curr_account.system_user_from_cache.id
          response = create_approvals_via_approval_service(act_on: act_on, approvers: approvers, user_id: user_id, auto_approver_id: auto_approvers, act_hash: act_hash, wf_event_id: wf_event_id, system_changes: fetch_system_changes(act_on, va_action)) || {}
        rescue => e
          Rails.logger.error("Error occurred when creating approvals in service - #{e.inspect}, backtrace - #{e.backtrace[0..10]}")
          NewRelic::Agent.notice_error(e, {account_id: Account.current.id, error: 'Workflow approval creation error'})
        ensure
          User.reset_current
        end
        return unless response && response[:approvals] && response[:approvals].any?
        approvers = curr_account.users.where(id: response[:approvals].map { |approval| approval[:member_id] } || []).select("id, name, email, #{User.last_name}")
        update_approval_status(act_on, response[:approvals].first)
        compute_action_changes(approvers)
      end

      private

      def compute_action_changes(approvers)
        action_changes = nil
        approvers.each do |approver|
          action_changes = va_action.external_attr[:rule].set_action_change(:send_approval_mail, {
            id: approver.id,
            name: approver.name
          }) if va_action.external_attr[:rule]
        end
        action_changes
      end

      def get_auto_approvers
        @auto_approver_id
      end

      def create_approvals_via_approval_service(act_on:, approvers:, user_id:, auto_approver_id:, act_hash:, wf_event_id:, system_changes:)
        params = {
          member_ids: approvers,
          auto_approvers: auto_approver_id,
          user_id: user_id,
          act_hash: act_hash,
          wf_event_id: wf_event_id,
          system_changes: {
            actor: ::Enrichment::Actor.new(
              {
                type: system_changes.dig(:automation, :type),
                id: ::Enrichment::Constant::USER_TYPE,
                name: ::Enrichment::Constant::AUTOMATION_NAME_BY_TYPES[system_changes.dig(:automation, :type)]
              }
            ),
            rule: system_changes[:rule]
          }
        }
        result = ::Approval::ApprovalActionService.call(params: params, parent_obj: act_on, options: {client_type: :private}, action: :create_workflow_approvals)
        handle_failure(result) unless result.success?
        result.response
      end

      def handle_failure(result)
        handler = ::Workflow::Exceptions::ExceptionHandler.new(:Approval)
        handler.handle_grpc_failure(result)
      end

      def log_approval_creation_info(act_on, curr_account, workflow_id)
        Rails.logger.tagged('send_approval_mail_action') { Rails.logger.info("account_id=#{curr_account.id},act_on_id=#{act_on.id},act_on_type=#{act_on_type(act_on)},act_on_approval_status=#{act_on.try(:approval_status)},workflow_id=#{workflow_id},request_uid=#{Thread.current[:message_uuid]}") }
      end

      def fetch_wf_event_id
        rule = va_action.external_attr[:rule]
        return if rule.blank? || rule.is_a?(VaRule)
        workflow = rule.workflow
        next_event = rule.send(:next_event, workflow)
        wf_event_id = next_event.try(:id) if next_event.present? && next_event.invisible? && next_event.approval_event?
        wf_event_id
      end

      # updating act_on's approval status in memory. The `create_workflow_approvals` call will return the approval status of the Approval set to which the approvals belong.
      # Hence, setting it to entity approval status
      def update_approval_status(act_on, approval)
        entity = act_on.is_a?(Helpdesk::Ticket) ? act_on.itil_ticket : act_on
        # Ideally approval status should be either Approved (if EOB and Auto approval enabled) or Requested for approvals created via workflows.
        Rails.logger.info("Setting approval status in memory. Approval status: #{::Approval::Record::Base::APPROVAL_STATUS_KEY_BY_ID[approval[:approval_level_status]].to_s}")
        entity.approval_status = approval[:approval_level_status]
      end
    end
  end
end

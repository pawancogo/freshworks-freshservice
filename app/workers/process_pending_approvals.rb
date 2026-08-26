# frozen_string_literal: true
class ProcessPendingApprovals < BaseWorker
  sidekiq_options queue: :process_pending_approvals, retry: 1

  # rubocop:disable Metrics/AbcSize
  def perform(args)
    set_current_user(args)
    args.symbolize_keys!
    return unless args[:group_id].present?
    group = Group.find_by(account_id: Account.current, id: args[:group_id])
    return unless group
    # fetch all pending approval module mapping of the group, cancel them and add agents and leaders to group silently
    pending_approvals = group.approval_module_mappings.preload(:approvals).requested
    pending_approvals.each do |pending_approval|
      pending_approval.actionable.user_addition_on_approval(pending_approval) if pending_approval.actionable_method.in?([0, 1, 2, 3])
      pending_approval.actionable.agent_groups.find_by(user_id: pending_approval.actionable_data).update_column(:leader, true) if pending_approval.actionable_method.eql?(4) && group.account.secret_groups_enabled? && group.restricted?
      pending_approval.approvals.requested_approvals.each { |approval| approval.update_column(:approval_status, Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:cancelled]) }
    end
    pending_approvals.update_all(approval_status: ApprovalModuleMapping::APPROVAL_KEYS_BY_TOKEN[:cancelled])
  rescue Exception => e
    NewRelic::Agent.notice_error(e, { args: args })
    raise e
  end
  # rubocop:enable Metrics/AbcSize
end

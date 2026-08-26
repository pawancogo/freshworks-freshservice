# frozen_string_literal: true

class PendingApprovalTransformer < Blueprinter::Transformer
  # rubocop:disable Metrics/AbcSize, Metrics/CyclomaticComplexity, Metrics/PerceivedComplexity
  def transform(result_hash, object, options = {})
    return unless Account.current.secret_groups_enabled?
    members_pending_approval, observers_pending_approval , leaders_pending_approval = [], [], []
    if object.is_a?(Agent)
      all_approvals = object.account.approval_module_mappings.to_a
      pending_approvals = all_approvals.select { |a| a.requested? && (a.agent_added? || a.grant_leader?) && a.actionable_data == object.user_id }
      pending_approvals.each do |approval|
        members_pending_approval << approval.actionable_id if approval.member_added?
        observers_pending_approval << approval.actionable_id if approval.observer_added?
      end
      result_hash.tap do
        result_hash[:member_of_pending_approval] = members_pending_approval
        result_hash[:observer_of_pending_approval] = observers_pending_approval if Account.current.agent_assignability_enabled?
      end
    elsif object.is_a?(Group)
      pending_approvals = object.approval_module_mappings.to_a.select { |approval| approval.requested? && (approval.agent_added? || approval.grant_leader?) }
      pending_approvals.each do |approval|
        members_pending_approval << approval.actionable_data if approval.member_added?
        observers_pending_approval << approval.actionable_data if approval.observer_added?
        leaders_pending_approval << approval.actionable_data if approval.leader_added?
      end
      result_hash.tap do
        result_hash[:members_pending_approval] = members_pending_approval
        result_hash[:leaders_pending_approval] = leaders_pending_approval
        result_hash[:observers_pending_approval] = observers_pending_approval if Account.current.agent_assignability_enabled?
      end
    end
    result_hash
  end
  # rubocop:enable Metrics/AbcSize, Metrics/CyclomaticComplexity, Metrics/PerceivedComplexity
end

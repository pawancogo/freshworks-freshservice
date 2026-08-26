# frozen_string_literal: true

module WorkloadHelper
  private

  def workload_and_pm_privilege?
    current_account.fr_pm_enabled? && current_user.pm_access?
  end

  def manage_project_members_workload?
    current_user.privilege?(:manage_own_projects) && current_user.privilege?(:manage_project_members_workload, nil, options: { check_for_any_workspace: true })
  end

  # accept id's in array of strings
  def permitted_members(ids)
    return [] if ids.blank?
    permitted_member_ids = ids.include?(current_user.id.to_s) ? [current_user.id] : []
    permitted_member_ids |= User.my_agent_groups_members.where(id: ids).map { |user| user.id } if current_user.privilege?(:manage_group_members_workload, nil, options: { check_for_any_workspace: true })
    permitted_member_ids |= Integrations::Freshrelease::Client.new&.my_projects_members_ids(ids.join(',')) || [] if ids.length != permitted_member_ids.length && workload_and_pm_privilege? && ids.present?
    permitted_member_ids
  end

  def requesters_workload?
    return true if ((action == :members) || (%i[filter_by_projects suggest_members].include?(action) && manage_project_members_workload?)) && current_user.requester_with_workload_access?
    false
  end
end

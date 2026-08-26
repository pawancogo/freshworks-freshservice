# frozen_string_literal: true

module Support::Catalog::Items::Access
  include Helpdesk::Permission::Ticket

  private

  def load_requester
    @requester = current_account.users.find_by(id: params[:requester_email_id]) if params[:requester_email_id].present?
    @requester ||= User.get_user_with_email(params[:requester_email], false, params[:workspace_id]) || current_user
  end

  def requester
    @requester ||= load_requester
  end

  def unaccessible_child_item_present?
    @item.package? && @item.additional_items.find do |item|
      selected_additional_items.include?(item.id) && item_access_denied?(item)
    end
  end

  def selected_additional_items
    @selected_additional_items ||= begin
      params[:requested_item_values].values.each_with_object([]) do |values, item_arr|
        item_arr << values[:item_id].to_i if values[:selected].eql?('true')
      end
    end
  end

  def mandatory_items_selected?
    !(@item || item).package? || (@item.mandatory_additional_item_ids(current_user) - selected_additional_items - br_unmandated_items).blank?
  end

  def item_access_denied?(item)
    item_selected?(item.display_id) && (item_unauthentic?(item) || item_not_visible?(item))
  end

  def item_selected?(display_id)
    params.dig('requested_item_values', display_id.to_s, 'selected').eql?('true')
  end

  def item_unauthentic?(item)
    item.id != params.dig('requested_item_values', item.display_id.to_s, 'item_id').to_i
  end

  def br_unmandated_items
    params[:br_non_mandated_bundle_ids].to_s.split(',').map(&:to_i)
  end

  def item_not_visible?(item, user = nil)
    # if user is not nil we will use that user otherwise we will use logged in user
    # when logged in agent raises a SR we check for agent's visibile items irrespective of the user in requester_email
    # when logged in requester raises a SR we consider the requester_email users's (agent or requesters) visible items
    user ||= current_user.agent? ? current_user : requester
    force_visibility_for_admin = WorkspaceStrategies::Helpers::ServiceCatalog.fetch('force_visibility_for_admin_in_support?')
    return false if !force_visibility_for_admin && user.agent? && user.admin_tasks
    user_workspace_ids = Workspace.fetch_accessible_workspace_ids
    return false unless user_workspace_ids.include?(item.workspace_id)
    return false unless WorkspaceStrategies::Helpers::ServiceCatalog.fetch(:item_visibility, item, user.tagged_workspace_id)
    group_visibilities_present?(item, user)
  end

  def group_visibilities_present?(item, user)
    if user.agent?
      if item.agent_group_visibility == WorkspaceStrategies::Helpers::ServiceCatalog.fetch('agent_group_visibility_scope')[:group_level]
        grp_ids = item.agent_group_visibilities.pluck(:group_id)
        grp_ids.present? && (grp_ids & user.agent_group_ids).blank?
      else
        grp_ids = item.agent_workspace_visibilities.pluck(:group_id)
        grp_ids.present? && (grp_ids & user.user_workspaces(:manage_tickets).map(&:display_id)).blank?
      end
    else
      grp_ids = item.requester_group_visibilities.pluck(:group_id)
      grp_ids.present? && (grp_ids & user.requester_group_ids).blank?
    end
  end

  def dropped_emails
    @_dropped_emails ||= begin
      emails = [params[:requester_email], params[:requested_for]]
      valid_emails = permissible_user_emails(emails)
      valid_emails[:dropped_emails].split(',')
    end
  end
end

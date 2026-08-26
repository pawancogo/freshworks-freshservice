# frozen_string_literal: true

# Helper module for workspace multiselect filter accessible
module WorkspaceMultiselectFilterAccessibleHelper
  def create_accessible
    if visibility.present?
      if Account.current.msp_ws_multi_select? && multi_workspace_agents_visibility?
        retrieve_workspace_ids.each do |workspace_id|
          accessibles << Admin::UserAccess.new( { account_id: account_id, workspace_id: workspace_id }.merge!(permitted_visibility_attributes)  )
        end
      else
        accessibles << Admin::UserAccess.new( { account_id: account_id }.merge!(permitted_visibility_attributes) )
      end
    end
    save
  end

  def save_accessible
    return if visibility.blank?
    if Account.current.msp_ws_multi_select? && multi_workspace_agents_visibility?
      handle_multi_workspace_accessible_save
    else
      handle_single_workspace_accessible_save
    end
  end

  private

  def handle_multi_workspace_accessible_save
    if accessible.visibility == Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:multi_workspace_agents]
      retrieve_workspace_ids.each do |workspace_id|
        @updated_accessible = accessibles.find_by(workspace_id: workspace_id)
        @updated_accessible.update(permitted_visibility_attributes)
      end
    else
      accessible.destroy
      retrieve_workspace_ids.each do |workspace_id|
        accessibles << Admin::UserAccess.new( { account_id: account_id, workspace_id: workspace_id }.merge!(permitted_visibility_attributes)  )
      end
      save
      @updated_accessible = accessible
    end
  end

  def handle_single_workspace_accessible_save
    if accessibles.size > 1
      accessibles.destroy_all
      accessibles << Admin::UserAccess.new( { account_id: account_id }.merge!(permitted_visibility_attributes) )
      save
      @updated_accessible = accessible
    else
      @updated_accessible = accessible
      @updated_accessible.update(permitted_visibility_attributes)
    end
  end

  # These helper methods are used to validate the permission of the accessible rule at filter model level
  # Checks if accessible rule allows only the current user
  def accessible_for_current_user?(accessible, user)
    accessible.only_me? && accessible.user_id == user.id
  end

  # Checks if accessible rule allows users in the same group
  def accessible_for_user_group?(accessible, user_group_ids)
    accessible.group_agents? && user_group_ids.include?(accessible.group_id)
  end

  # Checks if accessible rule allows users in the same workspace with single workspace visibility
  def accessible_for_workspace_agents?(accessible, user_workspace_ids)
    accessible.workspace_agents? && user_workspace_ids.include?(workspace_id)
  end

  # Checks if accessible rule allows users in the same workspace with multi workspace visibility
  def accessible_for_multi_workspace_agents?(accessible, user_workspace_ids)
    accessible.multi_workspace_agents? && user_workspace_ids.include?(accessible.workspace_id)
  end
end

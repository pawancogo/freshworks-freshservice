# frozen_string_literal: true
class BusinessRuleDelegator < BaseDelegator

  validate :name_uniqueness

  private

  # This function is used to check if the name is unique across all active workspaces
  # if the workspace is global, then it checks if the name is unique across all active workspaces
  # if the workspace is not global, then it checks if the name is unique across the global workspace and the current workspace
  def name_uniqueness
    workspaces_from_cache = Account.current.workspaces_from_cache
    active_workspace_ids = if Workspace.current&.global_workspace?
      workspaces_from_cache.where.not(state: Workspace::WORKSPACE_STATE[:archived]).pluck(:display_id)
    else
      global_workspace = workspaces_from_cache.find_by(display_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
      [global_workspace&.display_id, Workspace.current&.display_id]
    end
    errors.add(:base, I18n.t('js_translations.employee_onboarding.errors.name_already_exists', field_name: name.strip)) if Account.current.business_rules.where(workspace_id: active_workspace_ids.compact).where(module_type: module_type).where.not(id: id).exists?(name: name.strip)
  end

end

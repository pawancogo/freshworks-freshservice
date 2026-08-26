# frozen_string_literal: true
module ItilBusinessRule
  class ConfigDelegatorValidation < BaseDelegator
    validate :restrict_local_workspace, if: -> { ItilBusinessRule::Constants::MODULE_TYPE.slice(:ticket_task, :change_task, :problem_task).value?(module_type) }
    validate :name_uniqueness

    private

    # This function is used to check if the name is unique across all active workspaces
    # if the workspace is global, then it checks if the name is unique across all active workspaces
    # if the workspace is not global, then it checks if the name is unique across the global workspace and the current workspace
    def name_uniqueness
      active_workspaces = Workspace::Services::PublicInterface.new.active_workspaces_for_admin
      errors.add(:base, I18n.t('js_translations.employee_onboarding.errors.name_already_exists', field_name: name.strip)) if business_rule_with_same_name_exists?(active_workspaces)
    end

    def business_rule_with_same_name_exists?(active_workspaces)
      Account.current.business_rules.where(workspace_id: active_workspaces.compact).where(module_type: module_type).where.not(id: id).exists?(name: name.strip)
    end

    def restrict_local_workspace
      return unless Workspace.multi_workspace_mode?
      errors.add(:base, I18n.t('cmdb.import.errors.invalid_workspace')) unless Workspace.current && Workspace.current.global_workspace?
    end
  end
end

# frozen_string_literal: true
class UserRole < ApplicationRecord
  include UserRole::FreshidMethods
  self.table_name =  "user_roles"
  self.primary_key = :id

  belongs_to_account
  belongs_to :user
  belongs_to :role
  belongs_to :group, class_name: 'Group'

  after_commit :perform_user_role_changes_in_sandbox, on: [:create, :destroy]

  include Workspace::NonArchivedScope
  include ::InstanceManagementConcerns::SandboxConcern
  handle_sandbox_operation parent_module: 'user', parent_column: :user_id

  attr_accessor :allow_save, :allow_destroy

  def elevated_permissions
    permission_hsh = { role_id: role_id, assignment_scope: User::TOKEN_MAPPING_BY_SCOPE[scope], scope: scope, role_name: role.name }
    if account.workspace_level_permissions?
      permission_hsh.merge!({account_level_elevated: account_level_elevated, workspace_level_elevated: workspace_level_elevated, account_level_report_elevated: account_level_report_elevated, workspace_level_report_elevated: workspace_level_report_elevated, account_level_blocked: account_level_blocked, account_level_report_blocked: account_level_report_blocked})
    else
      permission_hsh.merge!({account_level_elevated: account_level_elevated, account_level_report_elevated: account_level_report_elevated})
    end
    permission_hsh = process_result_for_business_agent(permission_hsh) if user.business_team_addon_agent?
    permission_hsh = process_result_for_business_workspace(permission_hsh) if workspace&.business_workspace?
    permission_hsh
  end

=begin
  This method is used to check if co-pilot usage should be incremented or not
  When the account has esm enabled and user doesn't have co-pilot and role has co-pilot abilities
  @return [Boolean] returns true if co-pilot usage should be incremented
=end
  def update_co_pilot_usage?
    Account.current.freddy_copilot_addon? && Account.current.workspaces.visible.map(&:display_id).include?(workspace_id) && copilot_role_absent? && role.co_pilot_abilities?
  end

=begin
  This method is used to increment co-pilot usage for the account
=end
  def incr_co_pilot_usage
    return if Account.current.incr_co_pilot_usage
    errors.add(:base, 'copilot license limit reached')
    throw(:abort)
  end

=begin
  This method is used to decrement co-pilot usage for the account
=end
  def decr_co_pilot_usage
    Account.current.decr_co_pilot_usage
  end

  def save(...)
    log_save_action(:save)
    return super(...) if allow_save
    perform_custom_save(...)
  end

  def save!(...)
    log_save_action(:save!)
    return super(...) if allow_save
    perform_custom_save!(...)
  end

  def destroy!(...)
    log_save_action(:destroy!)
    return super(...) if allow_destroy
    perform_custom_destroy(...)
  end

  # hack to set account_id during signup when while creating account admin, Account.current is not set.
  def set_account_id
    return if account_id
    self.account_id = user.account_id
  end

  def set_workspace_id
    self.workspace_id = WorkspaceStrategies::Helpers::UserRole.fetch('default_workspace_id')
  end

  private

    def workspace
      Account.current.workspaces_from_cache_by_display_ids[workspace_id]
    end

    def perform_user_role_changes_in_sandbox
      return unless account.has_sandbox?
      prod_account = account
      @prod_role = account.roles.find_by(id: role_id)
      @prod_user = account.technicians.find_by(id: user_id)
      destroyed = destroyed? ? true : false
      begin
        Sharding.select_sandbox_shard do
          sandbox_account = Account.fetch_by_id(prod_account.sandbox_account_id).make_current
          if destroyed
            remove_user_role_in_sandbox(sandbox_account)
          else
            create_user_role_in_sandbox(sandbox_account)
          end
        end
      rescue => e
        NewRelic::Agent.notice_error(e)
      ensure
        Account.reset_current
        prod_account.make_current
      end
    end

    def create_user_role_in_sandbox(sandbox_account)
      find_by_attrs = {account_id: sandbox_account.id, user_id: user_id, role_id: role_id, group_id: group_id}
      find_by_attrs.merge!(workspace_id: workspace_id)

      user_role = UserRole.find_by(find_by_attrs)
      return if user_role.present?
      sb_role = sandbox_account.roles.find_by(id: role_id)
      sb_user = sandbox_account.users.find_by(id: user_id)
      return unless sb_user.present? && sb_user.agent.present?
      if sb_role.blank?
        sb_existing_role = sandbox_account.roles.find_by(name: @prod_role.name)
        return if sb_existing_role.present? and sb_existing_role.id != @prod_role.id
        sb_role = @prod_role.dup
        sb_role.account_id = sandbox_account.id
        sb_role.save!
        sb_role.update_column(:id, @prod_role.id)
      end
      return if scope == User::SCOPE_MAPPING_BY_TOKEN["specified_groups"]

      role_attrs = {role_id: role_id, scope: scope, group_id: group_id}
      role_attrs.merge!(workspace_id: workspace_id)

      sb_user.user_roles_attributes = [role_attrs]
      sb_user.save!
      new_user_role = sb_user.user_roles.find_by(find_by_attrs.slice(:role_id, :group_id))
      new_user_role.update_column(:id, id)
      sb_user.agent.save!
    end

    def remove_user_role_in_sandbox(sandbox_account)
      return if @prod_user.blank? || scope == User::SCOPE_MAPPING_BY_TOKEN["specified_groups"]

      find_by_attrs = {account_id: sandbox_account.id, user_id: user_id, role_id: role_id, group_id: group_id}
      find_by_attrs.merge!(workspace_id: workspace_id)

      user_role = UserRole.find_by(find_by_attrs)
      return if user_role.blank?
      sb_user = sandbox_account.users.find_by(id: user_id)
      sb_role = sandbox_account.roles.find_by(id: role_id)
      return unless sb_role.present? && sb_user.present? && sb_user.user_roles.count > 1
      RoleAssignmentService::Delete.new({user_role_obj: user_role, user_obj: sb_user}).call
      sb_user.save!
      sb_user.agent.save! if sb_user.agent.present?
    end

    def account_level_elevated
      acc_privilege = role.abilities & Helpdesk::Roles::ACCOUNT_LEVEL_ELEVATED_PERMISSION
      if !account.workspace_level_permissions? && User::TOKEN_MAPPING_BY_SCOPE[scope] != 'entire_helpdesk'
        acc_privilege |= role.abilities & Helpdesk::Roles::WORKSPACE_LEVEL_ELEVATED_PERMISSION
        acc_privilege = handle_announcement_elevation(acc_privilege)
      end
      filter_esm_privileges(acc_privilege)
    end

    def workspace_level_elevated
      return [] if User::TOKEN_MAPPING_BY_SCOPE[scope] == 'entire_helpdesk'
      ws_privilege = role.abilities & Helpdesk::Roles::WORKSPACE_LEVEL_ELEVATED_PERMISSION
      ws_elevated_privs = handle_announcement_elevation(ws_privilege)
      filter_esm_privileges(ws_elevated_privs)
    end

    def workspace_level_report_access_without_restricted_report_privilege_for_it
      ws_elevated_privs = ((role.report_abilities | role.abilities) & (Helpdesk::Roles::WORKSPACE_LEVEL_REPORT_ELEVATED_PERMISSIONS - RESTRICTED_REPORT_PRIVILEGES_FOR_IT_WORKSPACE))
      filter_esm_privileges(ws_elevated_privs)
    end

    def workspace_level_report_access_with_restricted_report_privilege_for_it
      ((role.report_abilities | role.abilities) & Helpdesk::Roles::WORKSPACE_LEVEL_REPORT_ELEVATED_PERMISSIONS)
    end

    def workspace_level_report_elevated
      workspace_level_report_access_without_restricted_report_privilege_for_it
    end

    def account_level_blocked
      role.abilities & Helpdesk::Roles::BLOCKED_PERMISSIONS
    end

    def account_level_report_blocked
      role.report_abilities & Helpdesk::Roles::REPORT_BLOCKED_PERMISSIONS
    end

    def account_level_report_elevated
      if !Account.current.workspace_level_permissions? && User::TOKEN_MAPPING_BY_SCOPE[scope] != 'entire_helpdesk'
        return workspace_level_report_access_without_restricted_report_privilege_for_it
        return workspace_level_report_access_with_restricted_report_privilege_for_it
      end

      role.report_abilities & Helpdesk::Roles::ACCOUNT_LEVEL_REPORT_ELEVATED_PERMISSIONS
    end

    def handle_announcement_elevation(privileges)
      if privileges&.include?(:create_announcements) & !privileges&.include?(:edit_announcements)
        privileges.delete(:create_announcements)
        privileges << :create_edit_own_announcements
      elsif privileges&.include?(:edit_announcements)
        privileges.delete(:create_announcements)
        privileges.delete(:edit_announcements)
        privileges << :create_edit_all_announcements
      end
      privileges
    end

    def process_result_for_business_agent(permission_hsh)
      business_agent_privileges = (BUSINESS_AGENT_PRIVILEGES_BY_NAME | BUSINESS_AGENT_ALLOWED_REPORT_PRIVILEGES)
      permission_hsh.each do |privilege_name, modified_privileges|
        next unless modified_privileges.is_a?(Array)
        permission_hsh[privilege_name] = modified_privileges & business_agent_privileges
      end
      permission_hsh[:business_agent_blocked_privileges] = role.abilities - business_agent_privileges - (Helpdesk::Roles::INVALID_PRIVILEGES - Helpdesk::Roles::ALLOW_PRIVILEGES)
      permission_hsh = process_result_for_ba_in_non_biz_ws(permission_hsh)
      permission_hsh
    end

    def process_result_for_business_workspace(permission_hsh)
      business_ws_privileges = Helpdesk::Roles::BUSINESS_WORKSPACE_PRIVILEGES | Helpdesk::Roles::ALLOW_PRIVILEGES
      permission_hsh.each do |privilege_name, modified_privileges|
        next unless modified_privileges.is_a?(Array)
        permission_hsh[privilege_name] = modified_privileges & business_ws_privileges
      end
      business_ws_blocked_privs = role.abilities - Helpdesk::Roles::INVALID_PRIVILEGES - business_ws_privileges
      permission_hsh[:business_ws_blocked_privileges] = filter_esm_privileges(business_ws_blocked_privs)
      permission_hsh
    end

    def block_privs_p2(it_ws_privilege)
      # here we along with role abilities we check report abilities as well dynamically
      (((role.report_abilities | role.abilities) - it_ws_privilege ) & (BUSINESS_AGENT_PRIVILEGES_BY_NAME | RESTRICTED_REPORT_PRIVILEGES_FOR_IT_WORKSPACE))
    end

    def process_result_for_ba_in_non_biz_ws(permission_hsh)
      return permission_hsh if workspace&.business_workspace?
      # slider condition for business agent
      it_ws_privilege = Helpdesk::Roles::BUSINESS_AGENT_IT_WS_PRIVILEGES - Helpdesk::Roles::UNACCESSIBLE_IT_WS_PRIVS_FOR_BUSINESS_AGENT_NEW
      blocked_privs = block_privs_p2(it_ws_privilege)
      blocked_privs = blocked_privs + [:edit_time_entries_false] if blocked_privs.present?
      permission_hsh[:business_agent_it_ws_blocked_privileges] = blocked_privs
      permission_hsh
    end

    def copilot_role_absent?
      !user.user_roles.includes(:role).exclude_archived_ws.any? { |user_role| user_role.role&.co_pilot_abilities? }
    end

    def log_save_action(method)
      Rails.logger.info "UserRole :: Overridden #{method} is triggered"
    end

    def perform_custom_save(*args, **kwargs)
      perform_validation = can_perform_validation?(kwargs)
      handle_save(perform_validation) ? true : false
    end

    def perform_custom_save!(*args, **kwargs)
      perform_validation = can_perform_validation?(kwargs)
      result = handle_save(perform_validation)
      raise ActiveRecord::RecordInvalid.new(self) unless result
      true
    end

    def perform_custom_destroy(*args, **kwargs)
      delete_record_via_sobj
    end

    def can_perform_validation?(options)
      options.blank? || options.fetch(:validate, true)
    end

    def handle_save(perform_validation = true)
      new_record? ? create_record_via_sobj(perform_validation) : update_record_via_sobj(perform_validation)
    end

    def create_record_via_sobj(perform_validation)
      RoleAssignmentService::Create.new({user_role_obj: self, user_obj: user, options: { perform_validation: perform_validation }}).call
    end

    def update_record_via_sobj(perform_validation)
      RoleAssignmentService::Update.new({user_role_obj: self, user_obj: user, options: { perform_validation: perform_validation }}).call
    end

    def delete_record_via_sobj
      RoleAssignmentService::Delete.new({user_role_obj: self, user_obj: user}).call
    end

    # Excludes privileges that are invalid for ESM SKU
    def filter_esm_privileges(privileges)
      return privileges unless account.esm_cloud_type?
      privileges - Helpdesk::Roles::ESM_CLOUD_UNACCESSIBLE_PRIVS
    end
end

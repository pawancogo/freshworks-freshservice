# frozen_string_literal: true

module RolesConcern
  extend ActiveSupport::Concern

  # Removes privileges that a user isn't eligible for
  def exclude_unaccessible_privileges(privileges, user = nil)
    return privileges if user.nil?
    if user.business_agent?
      return privileges & business_agent_allowed_privilege_mask
    end
    privileges
  end

  def mask_privileges(privileges)
    masked_privilege = 0
    privileges.each do |privilege|
      next unless PRIVILEGES_BY_NAME.include?(privilege)
      masked_privilege |= 2**PRIVILEGES[privilege]
    end
    masked_privilege
  end

  def create_role(user_role, default = false)
    role_params = {
      account_id: Account.current.id,
      name: user_role[0],
      default: default,
      privilege_list: user_role[1],
      description: user_role[2],
      modules_scope: Role.get_scopes(user_role[1]),
      role_type: user_role[4]
    }
    existing_role = Account.current.roles.find_by(name: user_role[0])
    if existing_role
      RoleUpdateService.new({role_params: role_params, role_obj: existing_role}).call
    else
      RoleCreateService.new({role_params: role_params}).call
    end
  end

  def create_role_with_report_privileges(user_role, default = false)
    Role.seed(:account_id, :name) do |role|
      role.account_id = Account.current.id
      role.name = user_role[0]
      role.default = default
      role.privilege_list = user_role[1]
      role.description = user_role[2]
      role.report_privileges = Role.reports_mask(user_role[3])
      role.modules_scope = Role.get_scopes(user_role[1])
      role.role_type = user_role[4]
    end

    Role.find_by(account_id: Account.current.id, name: user_role[0])
  end

  def remove_privileges_from_custom_roles(privileges, check_privi, inverse_cond = false)
    Account.current.roles.where(default: false).each do |role|
      cond = role.abilities.include?(check_privi)
      cond = inverse_cond ? !cond : cond
      next unless cond
      old_abilities= role.abilities.dup
      role.privilege_list = role.abilities - privileges
      RoleUpdateService.new({role_obj: role}).call if (old_abilities - role.abilities).present?
    end
  end

  private

  def business_agent_allowed_privilege_mask
    return mask_privileges(BUSINESS_AGENT_PRIVILEGES_BY_NAME | BUSINESS_AGENT_ALLOWED_REPORT_PRIVILEGES)
  end

  def add_privileges_to_roles(privilege_map = Itil::RolesConstants::PRIVILEGE_MIGRATION_MAP)
    Account.current.roles.each do |role|
      privilege_list = role.abilities
      privilege_map.each do |old_privilege, new_privileges|
        new_privileges.each do |new_privilege|
          privilege_list += [new_privilege.to_sym] if role.abilities.include?(old_privilege.to_sym) && !role.abilities.include?(new_privilege.to_sym)
        end
      end
      role.privilege_list = privilege_list
      begin
        RoleUpdateService.new({role_obj: role}).call
      rescue => e
        Rails.logger.error("Error while saving role #{role.id} with new privileges: #{e.message} for account #{Account.current.id}")
      end
    end
  end

  def remove_privilege_from_roles(privileges_to_remove = Itil::RolesConstants::PRIVILEGES_TO_REMOVE)
    Account.current.roles.each do |role|
      updated_privileges = role.abilities - privileges_to_remove
      next if updated_privileges == role.abilities # skip save if there's no change
      role.privilege_list = updated_privileges
      begin
        RoleUpdateService.new({role_obj: role}).call
      rescue => e
        Rails.logger.error("Error while saving role #{role.id} with removing privileges: #{e.message} for account #{Account.current.id}")
      end
    end
  end
end

account = Account.current

def self.build_privileges(role)
  privileges = role[1]
  # TODO Add view_itil_advanced_reports to Problem, Change, Release Manager and CMDB_ADMIN roles once reports migration is done
  privileges << :view_itil_advanced_reports if role[3].any? && !role[1].include?(:view_itil_advanced_reports)
  privileges
end

def self.get_scopes(privileges)
  scopes = {}
  Helpdesk::Roles::ALL_SCOPE_PERMISSION_MAP.each do |permission, scope_id|
    scopes[permission] = scope_id if privileges.include?(permission)
  end
  scopes
end

def self.remove_it_agent_role
  it_agent_role = Account.current.roles.find_by(default: true, name: Itil::RolesConstants::IT_AGENT_ROLE_NAME)
  RoleDeleteService.new({role_obj: it_agent_role}).call if it_agent_role.present?
end

if !account.cloned_account?
  user_roles = Helpdesk::Roles::ESSENTIALS_DEFAULT_ROLES
  user_roles.reject! { |role| (role[0].eql?(Itil::RolesConstants::ONBOARDING_SUPERVISOR) && !Account.current.features_included?(:employee_onboarding)) || (role[0].eql?(Itil::RolesConstants::OFFBOARDING_SUPERVISOR) && !Account.current.features_included?(:offboarding)) }
  user_roles.map do |role|
    role_params = {
      account_id: account.id,
      name: role[0],
      default: true,
      privilege_list: build_privileges(role),
      description: role[2],
      modules_scope: get_scopes(role[1]),
      role_type: role[4]
    }
    existing_role = account.roles.find_by(name: role[0])
    if existing_role.present?
      RoleUpdateService.new({role_params: role_params, role_obj: existing_role}).call
    else
      RoleCreateService.new({role_params: role_params}).call
    end
  end
  remove_it_agent_role
end

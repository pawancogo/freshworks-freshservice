# frozen_string_literal: true

module Seeds
  module Account
    module Itsm
      class Roles < Seeds::BaseFixture
        def seed
          return if current_account.cloned_account?

          seed_default_roles
        end

        private

        def seed_default_roles
          user_roles = Helpdesk::Roles::OTHER_DEFAULT_ESM_ROLES
          user_roles.reject! { |role| (role[0].eql?(Itil::RolesConstants::ONBOARDING_SUPERVISOR) && !current_account.features_included?(:employee_onboarding)) || (role[0].eql?(Itil::RolesConstants::OFFBOARDING_SUPERVISOR) && !current_account.features_included?(:offboarding)) || (role[0].eql?(Itil::RolesConstants::EXECUTIVE_INSIGHTS_ROLE_NAME) && (!current_account.er_executive_role? || !current_account.features_included?(:executive_insights_role))) }
          user_roles.map do |role|
            role_params = {
              account_id: current_account.id,
              name: role[0],
              default: true,
              privilege_list: build_privileges(role),
              description: role[2],
              modules_scope: get_scopes(role[1]),
              role_type: role[4]
            }
            existing_role = current_account.roles.find_by(name: role[0])
            if existing_role.present?
              RoleUpdateService.new({role_params: role_params, role_obj: existing_role}).call
            else
              RoleCreateService.new({role_params: role_params}).call
            end
          end
        end

        def build_privileges(role)
          privileges = role[1]
          # TODO Add view_itil_advanced_reports to Problem, Change, Release Manager and CMDB_ADMIN roles once reports migration is done
          privileges << :view_itil_advanced_reports if role[3].any? && !role[1].include?(:view_itil_advanced_reports)
          privileges
        end

        def get_scopes(privileges)
          Helpdesk::Roles::ALL_SCOPE_PERMISSION_MAP.select { |permission, _| privileges.include?(permission) }
        end
      end
    end
  end
end

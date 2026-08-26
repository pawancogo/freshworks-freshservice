# frozen_string_literal: true

module Seeds
  module Workspace
    module Itsm
      class Roles < Seeds::BaseFixture
        def seed
          return if current_workspace.it? || current_workspace.all_purpose? || current_workspace.blank_template? || current_workspace.cloned_workspace?

          seed_default_roles
        end

        private

        def seed_default_roles
          seedable_custom_roles = begin
            template_type_name = current_workspace.hr? ? ::Workspace::TEMPLATE_TYPE_BY_ID[current_workspace.template_type].to_s.upcase :
              ::Workspace::TEMPLATE_TYPE_BY_ID[current_workspace.template_type].to_s.camelize

            [
              { name: "#{template_type_name} Agent",
                privileges: Helpdesk::Roles::BUSINESS_TEAM_AGENT,
                description: BUSINESS_TEAM_AGENT_DESCRIPTION,
                type: Role::ROLE_TYPES[:data]
              },
              {
                name: "#{template_type_name} Team Supervisor",
                privileges: Helpdesk::Roles::BUSINESS_TEAM_SUPERVISOR + [:view_itil_advanced_reports],
                description: BUSINESS_TEAM_SUPERVISOR_DESCRIPTION,
                type: Role::ROLE_TYPES[:data]
              }
            ]
          end

          seedable_custom_roles.map do |role|
            role_params = {
              account_id: current_account.id,
              name: role[:name],
              default: false,
              privilege_list: role[:privileges],
              description: role[:description],
              modules_scope: Role.get_scopes(role[:privileges]),
              role_type: role[:type]
            }
            existing_role = current_account.roles.find_by(name: role[:name])
            if existing_role.present?
              RoleUpdateService.new({role_params: role_params, role_obj: existing_role}).call
            else
              RoleCreateService.new({role_params: role_params}).call
            end
          end
        end

        BUSINESS_TEAM_AGENT_DESCRIPTION = 'Can work on Tickets, Projects, Solutions, and Announcements. Cannot view reports'
        BUSINESS_TEAM_SUPERVISOR_DESCRIPTION = 'Can work on Tickets, Projects, Solutions, and Announcements. Can view and manage reports'
        private_constant :BUSINESS_TEAM_AGENT_DESCRIPTION, :BUSINESS_TEAM_SUPERVISOR_DESCRIPTION
      end
    end
  end
end

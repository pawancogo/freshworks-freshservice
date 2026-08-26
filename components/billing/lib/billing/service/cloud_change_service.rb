# frozen_string_literal: true
module Billing
  module Service
    class CloudChangeService
      def initialize(cloud_change_helper)
        @cloud_change_helper = cloud_change_helper
      end

      def call
        seed_itsm_data
        reassign_roles_to_agents if @cloud_change_helper.cb_ba_addon_plan?
      end

      private

      def seed_itsm_data
        populate_roles
        populate_itsm_ticket_types
      end

      def populate_roles
        SeedFu::PopulateSeed.populate(Itil::FeatureConstants::FIXTURE_PATHS, ['001b_roles_itsm.rb'])
        it_agent_role = Helpdesk::Roles::GENERIC_SIGNUP_ROLES.find { |a| a[0] == Itil::RolesConstants::IT_AGENT_ROLE_NAME }
        role_params = {
          account_id: current_account.id,
          name: it_agent_role[0],
          default: true,
          privilege_list: it_agent_role[1],
          description: it_agent_role[2],
          modules_scope: get_scopes(it_agent_role[1]),
          role_type: it_agent_role[4] || Role::ROLE_TYPES[:admin_and_data]
        }
        existing_role = current_account.roles.find_by(name: it_agent_role[0])
        if existing_role.present?
          RoleUpdateService.new({role_params: role_params, role_obj: existing_role}).call
        else
          RoleCreateService.new({role_params: role_params}).call
        end
      end

      def get_scopes(privileges)
        scopes = {}
        Helpdesk::Roles::ALL_SCOPE_PERMISSION_MAP.each do |permission, scope_id|
          scopes[permission] = scope_id if privileges.include?(permission)
        end
        scopes
      end

      def populate_itsm_ticket_types
        type_field = current_account.ticket_fields.find_by(field_type: 'default_ticket_type')
        existing_ticket_types = type_field.picklist_values
        existing_ticket_type_values = existing_ticket_types.map(&:value)
        max_position = existing_ticket_types.map(&:position).max
        unless existing_ticket_type_values.include?(TicketConstants::INCIDENT)
          max_position += 1
          type_field.picklist_values.create({value: TicketConstants::INCIDENT, position: max_position})
        end
        unless existing_ticket_type_values.include?(TicketConstants::SERVICE_REQUEST)
          max_position += 1
          type_field.picklist_values.create({value: TicketConstants::SERVICE_REQUEST, position: max_position})
        end
        current_account.clear_picklists_cache
        current_account.clear_ticket_fields_from_cache
        current_account.clear_ticket_types_from_cache
        update_account_data_version
      end

      def update_account_data_version
        DataVersion::Account.set(account_id: current_account.id, entity: Helpdesk::TicketField.name)
      end

      def reassign_roles_to_agents
        @cloud_change_helper.agents_to_convert.find_in_batches(batch_size: 300) do |agents_batch|
          agents_batch.each do |agent|
            agent.update(license_type: Agent.license_types['business_agent'])
            Rails.logger.info("Agent with id: #{agent.id} is converted to business agent")
          end
        end
      end

      def current_account
        Account.current
      end
    end
  end
end

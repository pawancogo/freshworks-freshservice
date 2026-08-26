# frozen_string_literal: true
module Workspaces
  module Managers
    class EssentialRolesNotSeededError < StandardError
    end
    module RolesHandler
      # Roles are expected to be seeded before access.
      WORKSPACE_MANAGER_ROLES = {
        esm_it_agent: [
          { all_of: [Itil::RolesConstants::B_TEAM_SUPERVISOR, Itil::RolesConstants::WORKSPACE_ADMIN_ROLE_NAME] },
        ],
        it_agent: [
          { all_of: [Itil::RolesConstants::IT_SUPERVISOR_ROLE_NAME, Itil::RolesConstants::WORKSPACE_ADMIN_ROLE_NAME] },
        ],
        business_agent: [
          {
            one_of: [Itil::RolesConstants::IT_SUPERVISOR_ROLE_NAME, Itil::RolesConstants::B_TEAM_SUPERVISOR],
            default: Itil::RolesConstants::B_TEAM_SUPERVISOR
          },
          { all_of: [Itil::RolesConstants::WORKSPACE_ADMIN_ROLE_NAME] }
        ]
      }.deep_freeze
      private_constant :WORKSPACE_MANAGER_ROLES

      def self.build_default_manager_roles
        default_manager_roles_config = {}
        WORKSPACE_MANAGER_ROLES.each_key do |license_type|
          default_manager_roles_config[license_type] = manager_default_roles_names(license_type)
        end
        default_manager_roles_config
      end

      def self.manager_roles_exists?(license_type, assigned_role_ids)
        return false if assigned_role_ids.blank?

        agent_type = cloud_based_agent_type(license_type)
        WORKSPACE_MANAGER_ROLES[agent_type].all? do |role_config|
          if role_config.key?(:all_of)
            (map_manager_role_names_to_ids(role_config[:all_of]) - assigned_role_ids).empty?
          elsif role_config.key?(:one_of)
            (map_manager_role_names_to_ids(role_config[:one_of]) & assigned_role_ids).any?
          else
            false
          end
        end
      rescue ::Workspaces::Managers::EssentialRolesNotSeededError
        Rails.logger.info("Essential roles not seeded for account: #{Account.current.id} agent type: #{license_type}")
        false
      end

      def self.manager_roles_ids_mapping
        role_names = Set.new
        WORKSPACE_MANAGER_ROLES.each do |_agent_type, license_roles_mapping|
          license_roles_mapping.each do |role_config|
            role_config.key?(:all_of) ? role_names.merge(role_config[:all_of]) : role_names.add(role_config[:default])
          end
        end
        exclude_invalid_roles!(role_names)
        roles_name_to_id_mapping(role_names.to_a)
      end

      def self.map_manager_role_names_to_ids(role_names)
        role_name_to_ids_mapping = ::Workspaces::Managers::Cache.manager_roles_ids_mapping
        role_names.map { |role_name| role_name_to_ids_mapping[role_name] }
      end

      private

      def self.manager_default_roles_names(license_type)
        manager_role_names = []
        WORKSPACE_MANAGER_ROLES[license_type].each do |role_config|
          if role_config.key?(:all_of)
            manager_role_names.push(*role_config[:all_of])
          elsif role_config.key?(:one_of)
            raise(StandardError, "Invalid role configuration: one_of should have a default value. config: #{role_config}") unless
              role_config[:default]
            manager_role_names << role_config[:default]
          else
            raise(StandardError, "Invalid role configuration for config: #{role_config}")
          end
        end
        manager_role_names
      end

      # @param [Array<String>] role_names
      # @return [Array<Integer>] Returns the IDs of the roles with the given names.
      def self.roles_name_to_id_mapping(role_names)
        role_ids_mapping = Role.where(name: role_names).select(:name, :id)
                               .each_with_object({}) do |role, name_to_id_mapping|
          name_to_id_mapping[role.name] = role.id
        end
        validate_roles_presence!(role_ids_mapping, role_names)
        role_ids_mapping
      end

      def self.validate_roles_presence!(roles_ids_mapping, role_names)
        return if roles_ids_mapping.values.compact.size == role_names.size

        raise(::Workspaces::Managers::EssentialRolesNotSeededError, "Some roles from #{role_names} are missing in account #{Account.current.id}")
      end

      def self.exclude_invalid_roles!(role_names)
        role_names.delete(Itil::RolesConstants::IT_SUPERVISOR_ROLE_NAME) if Account.current.esm_cloud_type?
      end

      def self.cloud_based_agent_type(license_type)
        Account.current&.esm_cloud_type? ? :esm_it_agent : license_type.to_sym
      end
    end
  end
end

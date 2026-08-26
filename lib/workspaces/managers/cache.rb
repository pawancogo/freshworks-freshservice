# frozen_string_literal: true
module Workspaces
  module Managers
    class Cache
      CACHE_KEYS = {
        manager_roles_name_to_id_mapping: :manager_roles_name_to_id_mapping,
        sole_manager_workspaces_mapping: :sole_manager_workspaces_mapping
      }

      # @param [Symbol] license_type
      # @return [Array<Integer>] Returns the essential role IDs for the given agent type.
      def self.manager_roles_ids_mapping
        RequestStore.fetch(CACHE_KEYS[:manager_roles_name_to_id_mapping]) do
          RolesHandler.manager_roles_ids_mapping
        end
      end

      def self.sole_manager_workspaces
        RequestStore.fetch(CACHE_KEYS[:sole_manager_workspaces_mapping]) { ::Agent.all_sole_workspace_managers }
      end

      def self.clear(key)
        raise ArgumentError, "Invalid cache key: #{key}" unless CACHE_KEYS.key?(key)
        RequestStore.delete(key)
      end
    end
  end
end

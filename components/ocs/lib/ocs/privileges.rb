# frozen_string_literal: true

module Ocs
  module Privileges
    extend self

    def for(user, path, method)
      privilege_for_esm_account(user, path, method)
    end

    # Returns a list of OCS schedule IDs for the user based on the given privilege
    def accessible_schedules(user, account, privilege)
      if user.privilege?(privilege, nil, options: { account_level_access: true })
        user.user_workspaces(privilege)
            .filter_map(&:groups_from_cache)
            .flatten
            .filter_map(&:ocs_schedule_id)
      else
        accessible_group_ids = user.accessible_groups(privilege)
        account.groups_from_cache
               .filter_map do |group|
          group.ocs_schedule_id if accessible_group_ids.include?(group.id) && group.ocs_schedule_id.present?
        end
      end
    end

    private

    # downstream privileges mapping is set in permission.properties in the oncall repo
    def privileges
      key = MemcacheKeys.key(:privileges, "oncall")
      cache_data = MemcacheKeys.get_from_cache(key)
      if cache_data.nil? || cache_data.is_a?(NullObject)
        cache_data = YAML.load_file(Engine.root.join('config', 'oncall_privileges.yml'))
        cache_data_in_memcache(key, cache_data)
      end
      MemcacheKeys.unset_null(cache_data)
    end

    def resource_privileges
      key = MemcacheKeys.key(:resource_privileges, "oncall")
      cache_data = MemcacheKeys.get_from_cache(key)
      if cache_data.nil? || cache_data.is_a?(NullObject)
        cache_data = YAML.load_file(Engine.root.join('config', 'oncall_resource_privilege_map.yml'))["resource_privileges"] || {}
        cache_data_in_memcache(key, cache_data)
      end
      MemcacheKeys.unset_null(cache_data)
    end

    def cache_data_in_memcache(key, cache_data)
      MemcacheKeys.cache(key, cache_data, 2.months.to_i)
    end

    def privilege_for_esm_account(user, path, method)
      Account.current.workspaces_from_cache_by_display_ids.map do |workspace_id, _workspace|
        {
          workspace_id: workspace_id,
          privileges: compute_encoded_privilege_value(user, options: { workspace_id: workspace_id }),
          agent_privileges: compute_encoded_agent_privilege_value(user, path, method, options: { workspace_id: workspace_id })
        }
      end
    end

    def compute_encoded_privilege_value(user, options: {})
      admin_privileges = privileges["admin"] || {}
      admin_privileges.inject(0) do |sum, (privilege, mask)|
        user.privilege?(privilege, nil, options: options) ? sum + (2**mask) : sum
      end.to_s
    end

    # TO-DO: FS-262020: Validate whether an agent has access to perform an action on a specific resource
    # in FS only, instead of retrieving a list of all objects the agent has access to and passing it to OCS.
    def compute_encoded_agent_privilege_value(user, path, method, options: {})
      agent_privileges = privileges["agent"] || {}
      required_privilege = find_privileges_required_for_path(path, method)
      return {} if required_privilege.nil?
      agent_privileges.each_with_object({}) do |(privilege, mask), agent_privilege_map|
        next unless required_privilege == privilege.to_s
        schedule_ids = accessible_schedules(user, Account.current, privilege)
        group_ids = Account.current.groups_from_cache.filter_map do |group|
          group.id if group.ocs_schedule_id.present? && schedule_ids.include?(group.ocs_schedule_id)
        end
        agent_privilege_map[(2**mask).to_s] = group_ids unless group_ids.empty?
      end
    end

    def find_privileges_required_for_path(path, method)
      return nil unless resource_privileges[method]
      resource_privileges[method].each do |pattern, privilege|
        regex = convert_pattern_to_regex(pattern)
        return privilege if path.include?(pattern) || path.match?(regex)
      end
      nil
    end

    def convert_pattern_to_regex(pattern)
      # Replace `{scheduleId}`, `{shiftId}` with `\d+` to match dynamic values
      regex_pattern = pattern.gsub(/\{[^}]+\}/, '\d+')
      /#{regex_pattern}/
    end
  end
end

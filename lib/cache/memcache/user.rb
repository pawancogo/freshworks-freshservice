module Cache::Memcache::User
  PREFETCH_BATCH_SIZE = 500

  # Privileges that are synthesized locally (not stored in the platform cache) and
  # must be excluded from cache drift comparisons to avoid false positives.
  CACHE_DRIFT_EXCLUDED_PRIVILEGES = %i[helpdesk_actions department_head].freeze

  module ClassMethods
    # Batch prefetch privileged_workspaces for multiple users in batched memcache calls
    # Uses get_multi for efficient batch fetching, reducing N network calls to N/BATCH_SIZE calls
    #
    # @param users [Array<User>, ActiveRecord::Relation] Users to prefetch data for
    # @return [void] Sets instance variables on users; return value not used by callers
    def prefetch_privileged_workspaces_for_users(users)
      return if users.blank?

      account = Account.current
      return if account.nil?
      # Skip prefetch if using platform cache directly or in shadow mode (where memcache is secondary)
      return if account.er_rbac_fid_read_api? || account.er_rbac_read_shadow_mode?

      user_by_key = build_user_by_cache_key(users)
      cache_misses_count = fetch_and_set_cached_workspaces(user_by_key)
      log_prefetch_stats(account, users.size, cache_misses_count)
    end

    private

    def build_user_by_cache_key(users)
      user_by_key = {}
      i = 0
      len = users.length
      while i < len
        user = users[i]
        key = MemcacheKeys.multi_key(:privileged_workspaces, user.account_id, user.id)
        user_by_key[key] = user
        i += 1
      end
      user_by_key
    end

    def fetch_and_set_cached_workspaces(user_by_key)
      cache_misses_count = 0

      user_by_key.keys.each_slice(Cache::Memcache::User::PREFETCH_BATCH_SIZE) do |key_batch|
        cached_values = MemcacheKeys.get_multi_from_cache(key_batch)

        key_batch.each do |key|
          user = user_by_key[key]
          if cached_values.key?(key)
            value = MemcacheKeys.unset_null(cached_values[key])
            user.instance_variable_set(:@privileged_workspaces_from_cache, value)
          else
            cache_misses_count += 1
          end
        end
      end

      cache_misses_count
    end

    def log_prefetch_stats(account, user_count, cache_misses_count)
      return unless account.privilege_cache_loggers?

      Rails.logger.info(
        "prefetch_privileged_workspaces: account=#{account.id} " \
        "users=#{user_count} hits=#{user_count - cache_misses_count} misses=#{cache_misses_count}"
      )
    end
  end

  def self.included(base)
    base.extend(ClassMethods)
  end

	def clear_agent_list_cache
    MemcacheKeys.delete_from_cache(MemcacheKeys.key(:agents, account_id))
    Account.current.instance_variable_set("@agents_from_cache", nil)
    MemcacheKeys.delete_from_cache(MemcacheKeys.key(:account_agents_details, account_id))
    return unless self.class.name.eql?("User")
    workspaces.each { |workspace| workspace.clear_workspace_agents_from_cache }
	end

	def clear_agent_name_cache
		MemcacheKeys.delete_from_cache(MemcacheKeys.key(:agent_names, self.account_id))
	end

  def privilege_groups_from_cache
    @privilege_groups_from_cache ||= begin
      key = MemcacheKeys.multi_key(:privilege_groups, account_id, id)
      MemcacheKeys.fetch(key) do
        privilege_groups_hash = {}
        agent.agent_groups.each do |agent_group|
          agent_group.abilities.each do |privilege|
            privilege_groups_hash[privilege] = [] if privilege_groups_hash[privilege].nil?
            privilege_groups_hash[privilege] << agent_group.group_id
          end
        end
        privilege_groups_hash
      end
    end
    @privilege_groups_from_cache
  end

  def should_cache_platform_data?(authz_version, local_version)
    if authz_version.nil? || authz_version.to_i < 0
      record_cache_mismatch_span(
        'Custom/Cache/version_check/invalid_version',
        type: :version_check,
        mismatch_type: 'invalid_authz_version',
        differences: { authz_version: authz_version.inspect, local_version: local_version }
      )
      return false
    end

    should_cache = authz_version.to_i >= local_version.to_i

    unless should_cache
      record_cache_mismatch_span(
        'Custom/Cache/version_check/version_mismatch',
        type: :version_check,
        mismatch_type: 'version_behind',
        differences: { authz_version: authz_version.to_i, local_version: local_version }
      )
    end

    should_cache
  end

  # Migration strategy for privilege groups:
  # 1. Default: er_rbac_read_shadow_mode=false, er_rbac_fid_read_api=false → memcache only (current legacy)
  # 2. Enable shadow mode: er_rbac_read_shadow_mode=true → compare platform vs memcache, return memcache
  # 3. Full migration: er_rbac_fid_read_api=true → return platform cache directly
  def privilege_groups_from_cache_esm
    if account.er_rbac_fid_read_api?
      Rails.logger.info "Full migration mode: using platform cache directly for privilege groups"
      privilege_groups_from_platform_cache
    elsif account.er_rbac_read_shadow_mode?
      Rails.logger.info "Shadow mode: comparing privilege group caches, returning memcache"
      # Shadow mode: Load platform cache for comparison/logging, but return memcache data
      privilege_groups_from_platform_cache  # Loads platform + compares with memcache
      privilege_groups_from_memcache  # Return old way
    else
      Rails.logger.info "Legacy mode: using memcache only for privilege groups"
      privilege_groups_from_memcache
    end
  end

  def privilege_groups_from_memcache
    Rails.logger.info "before update @privilege_groups_from_cache #{@privilege_groups_from_cache.inspect}" if Account.current.privilege_cache_loggers?
    @privilege_groups_from_cache ||= begin
      key = MemcacheKeys.multi_key(:privilege_groups_esm, account_id, id)
      MemcacheKeys.fetch_cas(key) do
        privilege_groups_hash = {}
        agent.reload.agent_groups.each do |agent_group|
          agent_group.abilities.each do |privilege|
            privilege_groups_hash[privilege] = {} if privilege_groups_hash[privilege].nil?
            WorkspaceStrategies::Helpers::UserRole.fetch('allowed_workspaces', workspace_id: agent_group.workspace_id).each do |workspace_id|
              privilege_groups_hash[privilege][workspace_id] ||= []
              privilege_groups_hash[privilege][workspace_id] << agent_group.group_id
            end
          end
        end
        privilege_groups_hash
      end
    end
    Rails.logger.info "privilege_groups_from_memcache for a:#{account_id} u:#{id} value: #{@privilege_groups_from_cache.inspect}" if Account.current.privilege_cache_loggers?
    @privilege_groups_from_cache
  end

  def privilege_groups_from_platform_cache
    Rails.logger.info "before update @privilege_groups_from_platform_cache #{@privilege_groups_from_platform_cache.inspect}" if Account.current.privilege_cache_loggers?
    @privilege_groups_from_platform_cache ||= begin
      key = MemcacheKeys.multi_key(:privileged_groups_platform, account_id, id)

      # Get from cache with CAS token for atomic updates
      cached_data, cas_token = MemcacheKeys.get_with_cas(key)

      if cached_data.nil?
        # Fetch from FreshID with version
        freshid_result = Users::Permissions::FreshidFetchService.call(user: self, fetch_type: :user_privileged_groups)
        privilege_groups_hash = freshid_result[:data]
        authz_version = freshid_result[:version]

        local_version = Users::Permissions::VersionManager.get_version_for_account(account_id)

        # Track whether caches match for version update decision
        cache_matches = true

        # Only compare and log if FreshID call was successful (version present)
        if authz_version.present?
          # Comparing platform privilege groups cache data from memcache privilege groups data
          should_cache = should_cache_platform_data?(authz_version, local_version)
          cache_matches = compare_and_log_caches(privilege_groups_from_memcache, privilege_groups_hash, :privilege_groups, authz_version, should_cache, local_version)
        end

        # Check if we should cache based on version comparison
        if should_cache_platform_data?(authz_version, local_version)
          Rails.logger.info "Caching privilege_groups with version check passed. account_id: #{account_id}, user_id: #{id}, authz_version: #{authz_version}, local_version: #{local_version}"
          # Cache with longer TTL using CAS for atomicity
          cached_value, expiry = MemcacheKeys.set_null(privilege_groups_hash)
          MemcacheKeys.set_with_cas(key, cached_value, cas_token, expiry)

          # Update local version based on mode and cache match status
          if should_update_version_despite_mismatch? || cache_matches
            Users::Permissions::VersionManager.update_version_for_account(account_id, authz_version)
            Rails.logger.info "Version updated to #{authz_version} for account #{account_id}"
          else
            Rails.logger.warn "Skipping version update due to cache mismatch in full migration mode: acc=#{account_id}, user=#{id}, version=#{authz_version}"
          end
        else
          Rails.logger.info "Skipping cache for privilege_groups. AuthZ version: #{authz_version}, Local version: #{local_version}"
          # Don't cache, just return the data from FID
        end

        privilege_groups_hash
      else
        MemcacheKeys.unset_null(cached_data)
      end
    end
    Rails.logger.info "privilege_groups_from_platform_cache for a:#{account_id} u:#{id} value: #{@privilege_groups_from_platform_cache.inspect}" if Account.current.privilege_cache_loggers?
    @privilege_groups_from_platform_cache
  end

  # This cache will store the privilege value as the key and the workspace's id which has that priv as key in array format
  # {manage_tickets: [w1, w2, w3], view_problems: [w1, w2], view_changes: [w2, w3], view_releases: [w4, w5]} here instead of storing the actual priv names, we are storing the priv values in privileges.yml to reduce the size of the cache
  # In MSP mode, if the user has privilege in global workspace, it would be granted to all workspaces
  #
  # Migration strategy:
  # 1. Default: er_rbac_read_shadow_mode=false, er_rbac_fid_read_api=false → memcache only (current legacy)
  # 2. Enable shadow mode: er_rbac_read_shadow_mode=true → compare platform vs memcache, return memcache
  # 3. Full migration: er_rbac_fid_read_api=true → return platform cache directly
  def privileged_workspace_from_cache
    if account.er_rbac_fid_read_api?
      Rails.logger.debug "Full migration mode: using platform cache directly"
      privileged_workspace_from_platform_cache
    elsif account.er_rbac_read_shadow_mode?
      Rails.logger.debug "Shadow mode: comparing caches, returning memcache"
      # Shadow mode: Load platform cache for comparison/logging, but return memcache data
      privileged_workspace_from_platform_cache  # Loads platform + compares with memcache
      privileged_workspace_from_memcache  # Return old way
    else
      Rails.logger.debug "Legacy mode: using memcache only"
      privileged_workspace_from_memcache
    end
  end

  def privileged_workspace_from_memcache
    @privileged_workspaces_from_cache ||= begin
      key = MemcacheKeys.multi_key(:privileged_workspaces, account_id, id)
      MemcacheKeys.fetch_cas(key) do
        privileged_workspaces_hash = {}
        Rails.logger.info "Updating privileged_workspace_from_memcache for a:#{account_id} u:#{id}" if Account.current.privilege_cache_loggers?
        get_workspace_privileges.includes(:workspace).each do |workspace_privilege|
          next if workspace_privilege.workspace.archived?
          workspace_privilege.abilities.each do |privilege|
            privileged_workspaces_hash[privilege] = [] if privileged_workspaces_hash[privilege].nil?
            privileged_workspaces_hash[privilege].concat(WorkspaceStrategies::Helpers::UserRole.fetch('allowed_workspaces', workspace_id: workspace_privilege.workspace_id))
          end
        end
        privileged_workspaces_hash
      end
    end
    Rails.logger.info "privileged_workspaces_from_cache for a:#{account_id} u:#{id}  value: #{@privileged_workspaces_from_cache.inspect}" if Account.current.privilege_cache_loggers?
    @privileged_workspaces_from_cache
  end

  def privileged_workspace_from_platform_cache
    @privileged_workspaces_from_platform_cache ||= begin
      key = MemcacheKeys.multi_key(:privileged_workspaces_platform, account_id, id)

      # Get from cache with CAS token for atomic updates
      cached_data, cas_token = MemcacheKeys.get_with_cas(key)

      if cached_data.nil?
        Rails.logger.info "Updating privileged_workspace_from_platform_cache for a:#{account_id} u:#{id}" if Account.current.privilege_cache_loggers?
        # Fetch from FreshID with version
        freshid_result = Users::Permissions::FreshidFetchService.call(user: self, fetch_type: :user_privileged_workspaces)
        privileged_workspaces_hash = freshid_result[:data]
        authz_version = freshid_result[:version]

        local_version = Users::Permissions::VersionManager.get_version_for_account(account_id)

        # Track whether caches match for version update decision
        cache_matches = true

        # Only compare and log if FreshID call was successful (version present)
        if authz_version.present?
          # Comparing platform privileged workspace cache data from memcache privileged workspace data
          should_cache = should_cache_platform_data?(authz_version, local_version)
          cache_matches = compare_and_log_caches(privileged_workspace_from_memcache, privileged_workspaces_hash, :privileged_workspaces, authz_version, should_cache, local_version)
        end

        # Check if we should cache based on version comparison
        if should_cache_platform_data?(authz_version, local_version)
          Rails.logger.info "Caching privileged_workspaces with version check passed. AuthZ version: #{authz_version}, Local version: #{local_version}"
          # Cache with longer TTL using CAS for atomicity
          cached_value, expiry = MemcacheKeys.set_null(privileged_workspaces_hash)
          MemcacheKeys.set_with_cas(key, cached_value, cas_token, expiry)

          # Update local version based on mode and cache match status
          if should_update_version_despite_mismatch? || cache_matches
            Users::Permissions::VersionManager.update_version_for_account(account_id, authz_version)
            Rails.logger.info "Version updated to #{authz_version} for account #{account_id}"
          else
            Rails.logger.warn "Skipping version update due to cache mismatch in full migration mode: acc=#{account_id}, user=#{id}, version=#{authz_version}"
          end
        else
          Rails.logger.info "Skipping cache for privileged_workspaces. AuthZ version: #{authz_version}, Local version: #{local_version}"
          # Don't cache, just return the data from FID
        end

        privileged_workspaces_hash
      else
        MemcacheKeys.unset_null(cached_data)
      end
    end
    Rails.logger.info "privileged_workspaces_from_platform_cache for a:#{account_id} u:#{id} value: #{@privileged_workspaces_from_platform_cache.inspect}" if Account.current.privilege_cache_loggers?
    @privileged_workspaces_from_platform_cache
  end

  def get_workspace_privileges
    Sidekiq.server? ? workspace_privileges.reload : workspace_privileges
  end
  def workspace_privileges_from_cache
    @workspace_privileges ||= begin
      key = MemcacheKeys.multi_key(:workspace_privileges, account_id, id)
      MemcacheKeys.fetch_cas(key) do
        workspace_privileges_hash = {}
        Rails.logger.info "Updating workspace_privileges_from_cache for a:#{account_id} u:#{id}" if Account.current.privilege_cache_loggers?
        workspace_privileges.includes(:workspace).each do |workspace_privilege|
          next if workspace_privilege.workspace.archived?
          workspace_privileges_hash[workspace_privilege.workspace_id] = {privileges_adv: workspace_privilege.privileges_adv}
          workspace_privileges_hash[workspace_privilege.workspace_id][:privilege_scope] = workspace_privilege.privilege_scope unless Account.current.old_sandbox?
        end
        workspace_privileges_hash
      end
    end
    Rails.logger.info "workspace_privileges_from_cache for a:#{account_id} u:#{id} value: #{@workspace_privileges.inspect}" if Account.current.privilege_cache_loggers?
    @workspace_privileges
  end

  # Adding below 2 methods to see cache db mismatch is not happening

  def permissible_scoped_modules
    @permissible_scoped_modules ||= begin
      permissible_scoped_modules = []
      CommonConstants::VIEW_PRIVILEGE_MAPPING.each do |mod, view_priv|
        permissible_scoped_modules << "#{mod}s" if privileged_workspace_from_cache[view_priv].present?
      end
      permissible_scoped_modules
    end
  end

	def clear_deactivated_agent_cache
		MemcacheKeys.delete_from_cache(MemcacheKeys.key(:deactivated_agents, self.account_id))
	end

  def unaccessible_group_ids_to_user
    @unaccessible_group_ids_to_user ||= begin
      key = MemcacheKeys.multi_key(:unaccessible_group_ids, account_id, id)
      MemcacheKeys.fetch(key) { ::Group.where("account_id = ? and restricted = true AND id not in (?)", account.id, agent_groups.pluck(:group_id).insert(0, 0)).ids }
    end
  end

  def unaccessible_workspace_ids_to_user
    @unaccessible_workspace_ids_to_user ||= begin
      key = MemcacheKeys.multi_key(:unaccessible_workspace_ids, account_id, id)
      MemcacheKeys.fetch(key) { (account.workspaces.where("account_id = ? and restricted = true AND display_id not in (?)", account.id, workspace_privileges.pluck(:workspace_id).insert(0, 0)).pluck(:display_id) + account.archived_ws_ids_from_cache).uniq }
    end
  end

  def clear_unaccessible_workspace_cache
    MemcacheKeys.delete_from_cache(MemcacheKeys.multi_key(:unaccessible_workspace_ids, account_id, id))
  end

  def clear_unaccessible_group_cache
    MemcacheKeys.delete_from_cache(MemcacheKeys.multi_key(:unaccessible_group_ids, account_id, id))
  end

  def clear_privilege_groups_esm_cache
    MemcacheKeys.clear_with_cas(MemcacheKeys.multi_key(:privilege_groups_esm, account_id, id))
    remove_instance_variable(:@privilege_groups_from_cache) if defined?(@privilege_groups_from_cache)
    return unless account.er_rbac_fid_read_api? || account.er_rbac_read_shadow_mode?
    MemcacheKeys.clear_with_cas(MemcacheKeys.multi_key(:privileged_groups_platform, account_id, id))
    remove_instance_variable(:@privilege_groups_from_platform_cache) if defined?(@privilege_groups_from_platform_cache)
  end

  def print_instance_variable
    if account.er_rbac_fid_read_api?
      Rails.logger.info "Print Privileged Workspaces From Platform Cache instance variable = #{@privileged_workspaces_from_platform_cache.inspect}"
      Rails.logger.info "Print Privilge Group From Platform Cache instance variable = #{@privilege_groups_from_platform_cache.inspect}"
    end
    Rails.logger.info "Print Privilge Group From Cache instance variable = #{@privilege_groups_from_cache.inspect}"
    Rails.logger.info "Print Privilged Workspaces From Cache instance variable = #{@privileged_workspaces_from_cache.inspect}"
    Rails.logger.info "Print Workspace Privieges instance variable = #{@workspace_privileges.inspect}"
  end

  def clear_agent_observer_group_ids_from_cache
    MemcacheKeys.delete_from_cache(MemcacheKeys.multi_key(:agent_observer_group_ids, account_id, id))
  end

  def clear_agent_member_group_ids_from_cache
    MemcacheKeys.delete_from_cache(MemcacheKeys.multi_key(:agent_member_group_ids, account_id, id))
  end

  def clear_cache
    clear_privileged_workspaces_cache
    clear_workspace_privileges_from_cache
    clear_unaccessible_workspace_cache
    clear_privilege_groups_esm_cache
    print_instance_variable if Account.current.privilege_cache_loggers?
  end

  def compare_and_log_caches(memcache, platform_cache, type, authz_version = nil, should_cache = nil, local_version = nil)
    memcache ||= {}
    platform_cache ||= {}
    return false unless type == :privileged_workspaces || type == :privilege_groups

    # Exclude report privileges from platform_cache before comparison
    platform_cache = platform_cache.except(*REPORT_PRIVILEGES.keys)
    # Locally-synthesized privileges are not present in the platform cache; omit from drift checks.
    memcache = memcache.except(*CACHE_DRIFT_EXCLUDED_PRIVILEGES)
    platform_cache = platform_cache.except(*CACHE_DRIFT_EXCLUDED_PRIVILEGES)

    Rails.logger.debug "Inside compare_and_log_caches memcache: #{memcache.inspect}"
    Rails.logger.debug "Inside compare_and_log_caches platform_cache: #{platform_cache.inspect}"

    # Quick key comparison first (cheapest check)
    if memcache.keys.sort != platform_cache.keys.sort
      key_diff = {
        only_in_memcache: (memcache.keys - platform_cache.keys),
        only_in_platform: (platform_cache.keys - memcache.keys)
      }

      local_version ||= Users::Permissions::VersionManager.get_version_for_account(account_id)

      Rails.logger.warn("#{type} cache mismatch detected, acc_id: #{account_id}, user_id: #{id}")
      Rails.logger.warn("Key differences: #{key_diff.inspect}, account_id: #{account_id}, user_id: #{id}, authz_version: #{authz_version}, local_version: #{local_version}, should_cache: #{should_cache}")

      # Record mismatch in OpenTelemetry span
      record_cache_mismatch_span(
        'Custom/Cache/compare_and_log_caches/key_mismatch',
        type: type,
        mismatch_type: 'key_difference',
        key_diff: key_diff,
        authz_version: authz_version,
        local_version: local_version,
        should_cache: should_cache
      )

      return false
    end

    # Value comparison with difference tracking (only if keys match)
    differences = compare_and_extract_differences(memcache, platform_cache, type)

    if differences.any?
      local_version ||= Users::Permissions::VersionManager.get_version_for_account(account_id)

      Rails.logger.warn("#{type} cache mismatch detected, acc_id: #{account_id}, user_id: #{id}")
      Rails.logger.warn("Value differences: #{differences.inspect}, account_id: #{account_id}, user_id: #{id}, authz_version: #{authz_version}, local_version: #{local_version}, should_cache: #{should_cache}")

      # Record mismatch in OpenTelemetry span
      record_cache_mismatch_span(
        'Custom/Cache/compare_and_log_caches/value_mismatch',
        type: type,
        mismatch_type: 'value_difference',
        differences: differences,
        authz_version: authz_version,
        local_version: local_version,
        should_cache: should_cache
      )

      false
    else
      Rails.logger.info("No #{type} cache mismatch detected, acc_id: #{account_id}, user_id: #{id}")
      true
    end
  end

  def record_cache_mismatch_span(span_name, type:, mismatch_type:, **options)
    attributes = {
      'cache.type' => type.to_s,
      'cache.mismatch_type' => mismatch_type.to_s
    }

    attributes['account.id'] = account_id if account_id.present?
    attributes['user.id'] = id if id.present?

    attributes['cache.authz_version'] = options[:authz_version] if options[:authz_version].present?

    attributes['cache.local_version'] = options[:local_version] if options[:local_version].present?
    attributes['cache.should_cache'] = options[:should_cache] if options[:should_cache] != nil

    if options[:key_diff]
      attributes['cache.only_in_memcache'] = options[:key_diff][:only_in_memcache].join(',')
      attributes['cache.only_in_platform'] = options[:key_diff][:only_in_platform].join(',')
    elsif options[:differences]
      attributes['cache.affected_privileges'] = options[:differences].keys.join(',')
      attributes['cache.difference_count'] = options[:differences].size
    end

    OpenTelemetry.tracer_provider.tracer.in_span(span_name, attributes: attributes) do
    end
  rescue => e
    Rails.logger.error("Failed to record cache mismatch span: #{e.message}")
  end

  def compare_and_extract_differences(memcache, platform_cache, type)
    case type
    when :privileged_workspaces
      extract_workspace_differences(memcache, platform_cache)
    when :privilege_groups
      extract_group_differences(memcache, platform_cache)
    else
      {}
    end
  end

  def extract_workspace_differences(memcache, platform_cache)
    differences = {}
    memcache.each do |privilege, mem_workspaces|
      plat_workspaces = platform_cache[privilege]
      mem_sorted = Array(mem_workspaces).sort.uniq
      plat_sorted = Array(plat_workspaces).sort.uniq

      next if mem_sorted == plat_sorted

      differences[privilege] = {
        only_in_memcache: (mem_sorted - plat_sorted),
        only_in_platform: (plat_sorted - mem_sorted)
      }
    end
    differences
  end

  def extract_group_differences(memcache, platform_cache)
    differences = {}
    memcache.each do |privilege, mem_sub_hash|
      plat_sub_hash = platform_cache[privilege]
      diff = extract_single_group_diff(mem_sub_hash, plat_sub_hash)
      differences[privilege] = diff if diff
    end
    differences
  end

  def extract_single_group_diff(mem_sub_hash, plat_sub_hash)
    unless mem_sub_hash.is_a?(Hash) && plat_sub_hash.is_a?(Hash)
      return {
        structural_mismatch: {
          memcache_type: mem_sub_hash.class.name,
          platform_type: plat_sub_hash.class.name,
          memcache_value: mem_sub_hash,
          platform_value: plat_sub_hash
        }
      }
    end

    if mem_sub_hash.keys.sort != plat_sub_hash.keys.sort
      return {
        workspace_key_mismatch: {
          only_in_memcache: (mem_sub_hash.keys - plat_sub_hash.keys),
          only_in_platform: (plat_sub_hash.keys - mem_sub_hash.keys)
        }
      }
    end

    workspace_diffs = {}
    mem_sub_hash.each do |workspace_id, mem_groups|
      plat_groups = plat_sub_hash[workspace_id]
      mem_sorted = Array(mem_groups).sort.uniq
      plat_sorted = Array(plat_groups).sort.uniq

      next if mem_sorted == plat_sorted

      workspace_diffs[workspace_id] = {
        only_in_memcache: (mem_sorted - plat_sorted),
        only_in_platform: (plat_sorted - mem_sorted)
      }
    end
    workspace_diffs.presence
  end

  # Determines whether to update version on cache mismatch based on migration phase
  # Shadow mode: always update (performance > purity, learning phase)
  # Full migration: skip on mismatch (accuracy > performance, production phase)
  def should_update_version_despite_mismatch?
    !account.er_rbac_fid_read_api?
  end
end

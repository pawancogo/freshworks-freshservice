module Cache::Memcache::Group

  include MemcacheKeys

  def clear_cache
    MemcacheKeys.delete_from_cache(MemcacheKeys.key(:account_groups, self.account_id))
    # Remove workspace group cache
    Workspace.find_by(account_id: account_id, display_id: workspace_id)&.clear_workspace_groups_from_cache
    # Clear restricted group ids cache if restricted attribute changed
    clear_restricted_group_ids_cache_if_needed
  end

  def members_count_from_cache
    @_members_count ||= begin
      key = MemcacheKeys.multi_key(:agent_group_members_count, account_id, id)
      MemcacheKeys.fetch(key) { agent_groups.count }
    end
  end

  def clear_members_count_cache
    @_members_count = nil
    MemcacheKeys.delete_from_cache(MemcacheKeys.multi_key(:agent_group_members_count, account_id, id))
  end

  private

  def clear_restricted_group_ids_cache_if_needed
    # Only agent groups (type: 'Group') can be restricted, skip for requester groups
    return unless agent_group?

    # Clear cache on create/destroy or when restricted attribute changes
    return unless destroyed? || previous_changes.key?(:restricted) || previous_changes.key?(:id)

    Account.current&.clear_restricted_group_ids_from_cache
  end

end
module Cache::Memcache::Agent

  include MemcacheKeys
	
  def clear_available_quests_cache!
    MemcacheKeys.memcache_delete(AVAILABLE_QUEST_LIST)
  end

  def observer_group_ids_from_cache
    @_observer_group_ids_from_cache ||=
      begin
        key = MemcacheKeys.multi_key(:agent_observer_group_ids, account_id, user_id)
        MemcacheKeys.fetch(key) do
          member_observer_groups.where(observer: true).pluck(:group_id).uniq
        end
      end
  end

  def member_group_ids_from_cache
    @_member_group_ids_from_cache ||=
      begin
        key = MemcacheKeys.multi_key(:agent_member_group_ids, account_id, user_id)
        MemcacheKeys.fetch(key) do
          member_observer_groups.where(observer: false).pluck(:group_id).uniq
        end
      end
  end
end

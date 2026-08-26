module Cache::Memcache::Itil::Announcement

  def unread_announcement_from_cache(user_id=nil)
    user_id ||= User.current.try(:id)
    read_ids = get_others_smembers(Redis::RedisKeys.multi_key(:read_announcement_ids, Account.current.id, user_id)) 
    itil_announcements.esm_applicable.unread_active_announcements(read_ids).includes(user: :avatar).to_a
    # key = MemcacheKeys.multi_key(:unread_announcements, Account.current.id, user_id)
    # fetch_with_lowest_enddate_expiry(key,read_ids)
  end

  # def clear_unread_announcements_cache
  #   Account.current.agents.each do |agent|
  #     clear_unread_announcements_cache_for_user(agent.user)
  #   end
  # end

  # def clear_unread_announcements_cache_for_user(user)
  #   key = MemcacheKeys.multi_key(:unread_announcements, Account.current.id, user.id)
  #   MemcacheKeys.delete_from_cache(key)
  # end

  # def fetch_with_lowest_enddate_expiry(key,read_ids)
  #     cache_data = MemcacheKeys.get_from_cache(key)
  #     if cache_data.nil?
  #       data = self.itil_announcements.unread_active_announcements(read_ids).includes(user: :avatar).to_a
  #       MemcacheKeys.cache(key, (cache_data = MemcacheKeys.set_null(data)), calculate_expiry(data))
  #     end
  #     MemcacheKeys.unset_null(cache_data)
  # end

  # def calculate_expiry(announcements)
  #   announcement = announcements.select{|announcement| announcement if announcement.planned_end_date}.first
  #   end_date = announcement.try(:planned_end_date)
  #   return nil if end_date.nil? 
  #   expiry = end_date - Time.now.utc
  #   return expiry.send("seconds")
  # end
end

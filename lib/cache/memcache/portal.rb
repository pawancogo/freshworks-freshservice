module Cache::Memcache::Portal

  module ClassMethods
    def fetch_by_url(url)
      return if url.blank?
      key = MemcacheKeys.key(:portal_by_url, url)
      MemcacheKeys.fetch(key) { where(portal_url: url).first }
    end
  end

  def self.included(base)
    base.extend ClassMethods
  end

  def clear_portal_cache

    if @all_changes.key?(:portal_url)
      @all_changes[:portal_url].each do |url|
        key = MemcacheKeys.key(:portal_by_url, url)
        MemcacheKeys.delete_from_cache key
      end
    else
      key = MemcacheKeys.key(:portal_by_url, @old_object.portal_url)
      MemcacheKeys.delete_from_cache key
    end

    if @old_object.main_portal
      key = MemcacheKeys.key(:account_main_portal, @old_object.account_id)
      MemcacheKeys.delete_from_cache key
      @old_object.account.remove_instance_variable(:@main_portal_cache) if @old_object.account.instance_variable_defined?(:@main_portal_cache)
    end
  end

  def clear_portal_specific_cache(main_portal, account, url = nil)
    if main_portal
      key = MemcacheKeys.key(:account_main_portal, account.id)
      MemcacheKeys.delete_from_cache key
      account.remove_instance_variable(:@main_portal_cache) if account.instance_variable_defined?(:@main_portal_cache)
    else
      key = MemcacheKeys.key(:portal_by_url, url)
      MemcacheKeys.delete_from_cache key
    end
  end

  def fetch_template
    key = MemcacheKeys.multi_key(:portal_template, self.account_id, self.id)
    MemcacheKeys.fetch(key) { ::Portal::Template.where(portal_id: self.id).first }
  end

  def whitelisted_ip_from_cache
    @whitelisted_ip_from_cache ||= begin
      key = MemcacheKeys.multi_key(:portal_whitelisted_ip, account_id, id)
      MemcacheKeys.fetch(key) { ::WhitelistedIp.find_by(portal_id: id) }
    end
  end

  def clear_whitelisted_ip_cache
    @whitelisted_ip_from_cache = nil
    key = MemcacheKeys.multi_key(:portal_whitelisted_ip, account_id, id)
    MemcacheKeys.delete_from_cache(key)
  end
end

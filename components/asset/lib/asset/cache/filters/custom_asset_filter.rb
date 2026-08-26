module Asset::Cache::Filters::CustomAssetFilter
  
  def self.included(base)
    base.extend ClassMethods
    base.send :include, InstanceMethods
  end

  module ClassMethods
    def my_filters(user=User.current)
      key = self.user_asset_filters_memcache_key( user, Account.current )
      MemcacheKeys.fetch(key) do
        self.joins("JOIN admin_user_accesses acc ON acc.account_id =  wf_filters.account_id AND acc.accessible_id = wf_filters.id AND acc.accessible_type = 'Wf::Filter'")
        .where(sanitize_sql_array(["acc.VISIBILITY=#{Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:all_agents]} OR
          (acc.VISIBILITY=#{Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:only_me]} and acc.user_id=#{user.id})"]))
        .order('created_at desc').includes(:accessibles).to_a
      end
    end

    def user_asset_filters_memcache_key(user,account=Account.current)
      MemcacheKeys::USER_ASSET_FILTERS % { :account_id => account.id,:user_id => user.id }
    end
  end

  module InstanceMethods
    def clear_cache
      acc = Account.current || account
      acc.agents_from_cache.each do |agent|
        delete_key(agent.user, acc)
      end
    end

    def clear_cache_on_create_and_delete
      acc = Account.current || account
      filter_accessible = visibility.nil? ? cached_accessible : visibility
      if filter_accessible[:visibility].to_i == Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:only_me]
        delete_key(User.current, acc)
      else
        clear_cache
      end
    end

    def delete_key(user, acc)
      key = user_asset_filters_memcache_key( user, acc )
      MemcacheKeys.delete_from_cache(key)
    end

    def user_asset_filters_memcache_key(user,account=Account.current)
      MemcacheKeys::USER_ASSET_FILTERS % { :account_id => account.id,:user_id => user.id }
    end
  end
end

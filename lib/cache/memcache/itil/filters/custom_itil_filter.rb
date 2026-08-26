module Cache::Memcache::Itil::Filters::CustomItilFilter
  
  def self.included(base)
    base.extend ClassMethods
    base.extend FetchKeyMethods
    base.send :include, FetchKeyMethods
    base.send :include, Cache::Memcache::Helpdesk::Filters::CustomTicketFilter
  end

  module ClassMethods
    def my_filters(user,mod)
      key = self.send("user_#{mod}_filters_memcache_key", user, Account.current )
      MemcacheKeys.fetch(key) do
        esm_user_filters(user, mod).select { |filter| Account.current.workspaces_from_cache_by_display_ids.key?(filter.workspace_id) }
      end
    end

    def esm_user_filters(user, mod)
      # distinct is used to avoid duplicate filters for the same user
      # because the same filter can be accessible to the user in multiple workspaces
      ws_ids = mod.eql?(:ittask) ? user.user_workspaces_for_privileges(Task::FilterConstants::TASK_VIEW_PRIVILEGES).map(&:display_id) : user.user_workspaces("view_#{mod.to_s.pluralize}".to_sym).map(&:display_id)
      joins("JOIN admin_user_accesses acc ON acc.account_id =  wf_filters.account_id AND acc.accessible_id = wf_filters.id AND acc.accessible_type = 'Wf::Filter'
      LEFT JOIN agent_groups ON acc.group_id=agent_groups.group_id AND acc.account_id = agent_groups.account_id")
      .where(["(acc.visibility = ? AND acc.workspace_id IN (?)) OR (acc.VISIBILITY= ? AND wf_filters.workspace_id IN (?)) OR acc.VISIBILITY= ? OR agent_groups.user_id= (?) OR (acc.VISIBILITY= ? AND acc.user_id= (?))", Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:multi_workspace_agents], ws_ids, Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:workspace_agents], ws_ids, Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:all_agents], user.id, Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:only_me], user.id])
      .includes(:accessibles)
      .select("wf_filters.*, acc.user_id").distinct
      .order('created_at desc').to_a
    end
  end

  module FetchKeyMethods
    
    def  user_change_filters_memcache_key(user, acc)
      MemcacheKeys.multi_key(:user_change_filters,acc.id,user.id)
    end

    def user_problem_filters_memcache_key(user, acc)
      MemcacheKeys.multi_key(:user_problem_filters,acc.id,user.id)
    end

    def user_release_filters_memcache_key(user, acc)
      MemcacheKeys.multi_key(:user_release_filters,acc.id,user.id)
    end

    def user_ittask_filters_memcache_key(user, acc)
      MemcacheKeys.multi_key(:user_custom_task_filters, acc.id, user.id)
    end
  end
end
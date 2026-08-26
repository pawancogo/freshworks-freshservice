module Cache::Memcache::Helpdesk::Filters::CustomTicketFilter

  def self.included(base)
    base.extend ClassMethods
    base.send :include, InstanceMethods
  end

  module ClassMethods
    def my_ticket_filters(user)
      key = self.user_ticket_filters_memcache_key(user)
      MemcacheKeys.fetch(key) do
        esm_user_ticket_filters(user).select { |filter| Account.current.workspaces_from_cache_by_display_ids.key?(filter.workspace_id) }
      end
    end

    def esm_user_ticket_filters(user)
      # distinct is used to avoid duplicate filters for the same user
      # because the same filter can be accessible to the user in multiple workspaces
      ws_ids = user.user_workspaces(:manage_tickets).map(&:display_id)
      joins("JOIN admin_user_accesses acc ON acc.account_id =  wf_filters.account_id AND
      acc.accessible_id = wf_filters.id AND acc.accessible_type = 'Wf::Filter'
      LEFT JOIN agent_groups ON acc.group_id=agent_groups.group_id AND acc.account_id = agent_groups.account_id").includes(:accessibles).where(
      ["(acc.visibility = ? AND acc.workspace_id IN (?)) OR (acc.VISIBILITY= ? AND wf_filters.workspace_id IN (?)) OR acc.visibility = ? OR agent_groups.user_id = ? OR (acc.visibility = ? AND acc.user_id = ?)",
      Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:multi_workspace_agents], ws_ids,
      Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:workspace_agents], ws_ids,
      Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:all_agents], user.id,
      Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:only_me], user.id ])
      .select("wf_filters.*, acc.user_id").distinct
      .order('created_at desc').to_a
    end

    def user_ticket_filters_memcache_key(user,account=Account.current)
      MemcacheKeys.multi_key(:user_ticket_filters,account.id,user.id)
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
      elsif (filter_accessible[:visibility].to_i) == Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:group_agents]
        acc.groups_from_cache.detect{|arg| arg.id== filter_accessible[:group_id].to_i}.agents.each do |user| 
          delete_key(user, acc)    
        end
      else
        clear_cache
      end
    end

    def delete_key(user, acc)
      key = send("user_#{model_class_name.split('::')[1].downcase}_filters_memcache_key",user, acc )
      MemcacheKeys.delete_from_cache(key)
    end

    def user_ticket_filters_memcache_key(user,account=Account.current)
      MemcacheKeys.multi_key(:user_ticket_filters,account.id,user.id)
    end

    def user_ticket_boards_memcache_key(user, account = Account.current)
      MemcacheKeys.multi_key(:user_ticket_boards, account.id, user.id)
    end

    def group_updation_clear_cache(acc = Account.current)
      filter_models = %w(ticket ittask)
      filter_models.push('problem', 'change', 'release') if Account.current.features_included?(:itil_modules)
      board_models = ['ticket']
      model_clear_cache(:filters, filter_models, acc)
      model_clear_cache(:boards, board_models, acc)
    end
    alias_method :clear_filters_cache, :group_updation_clear_cache
  end

  private

  def delete_from_cache(user,acc)
    key = user_filters_memcache_key(user,acc)
    MemcacheKeys.delete_from_cache(key)
  end

  def model_clear_cache(type, models, acc)
    models.each do |mod|
      MemcacheKeys.delete_from_cache(send("user_#{mod}_#{type}_memcache_key", user, acc))
    end
  end
end

# frozen_string_literal: true
module Cache::Memcache::Board::TicketBoard
  def self.included(base)
    base.extend ClassMethods
    base.send :include, InstanceMethods
  end

  module ClassMethods
    def my_ticket_boards(user)
      key = user_ticket_boards_memcache_key(user)
      MemcacheKeys.fetch(key) do
        esm_user_boards(user)
      end
    end

    def user_ticket_boards_memcache_key(user, account = Account.current)
      MemcacheKeys.multi_key(:user_ticket_boards, account.id, user.id)
    end

    def esm_user_boards(user)
      ws_ids = user.user_workspaces(:manage_tickets).map(&:display_id)
      joins("JOIN admin_user_accesses acc ON acc.account_id =  wf_filters.account_id AND
        acc.accessible_id = wf_filters.id AND acc.accessible_type = 'Wf::Filter'
        LEFT JOIN agent_groups ON acc.group_id=agent_groups.group_id AND acc.account_id = agent_groups.account_id").includes(:accessibles).where(
        ['wf_filters.type = ? AND ((acc.visibility = ? AND acc.workspace_id IN (?)) OR (acc.VISIBILITY= (?) AND wf_filters.workspace_id IN (?)) OR acc.visibility = ? OR agent_groups.user_id = ? OR (acc.visibility = ? AND acc.user_id = ?))',
         Board::TicketBoard, Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:multi_workspace_agents], ws_ids, Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:workspace_agents], ws_ids, Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:all_agents], user.id,
         Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:only_me], user.id ])
         .select("wf_filters.*, acc.user_id").distinct
         .order('created_at desc').to_a
    end

    def non_esm_user_boards(user)
      joins("JOIN admin_user_accesses acc ON acc.account_id =  wf_filters.account_id AND
        acc.accessible_id = wf_filters.id AND acc.accessible_type = 'Wf::Filter'
        LEFT JOIN agent_groups ON acc.group_id=agent_groups.group_id AND acc.account_id = agent_groups.account_id").includes(:accessibles).where(
        ['wf_filters.type = ? AND (acc.visibility = ? OR agent_groups.user_id = ? OR (acc.visibility = ? AND acc.user_id = ?))',
         Board::TicketBoard, Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:all_agents], user.id,
         Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:only_me], user.id ]).order('created_at desc').to_a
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
      case filter_accessible[:visibility].to_i
      when Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:only_me]
        delete_key(User.current, acc)
      when Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:group_agents]
        acc.groups_from_cache.detect { |arg| arg.id == filter_accessible[:group_id].to_i }.agents.each do |user|
          delete_key(user, acc)
        end
      else
        clear_cache
      end
    end

    def delete_key(user, acc)
      key = send('user_ticket_boards_memcache_key', user, acc)
      MemcacheKeys.delete_from_cache(key)
    end

    def user_ticket_boards_memcache_key(user, account = Account.current)
      MemcacheKeys.multi_key(:user_ticket_boards, account.id, user.id)
    end
  end
end

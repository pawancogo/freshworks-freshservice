# frozen_string_literal: true
module Cache
  module Memcache
    module CustomWorkspaceFilter
      def self.included(base)
        base.extend ClassMethods
        base.include InstanceMethods
      end

      module ClassMethods
        def my_workspace_filters(user)
          @my_workspace_filters ||= {}
          @my_workspace_filters[user.id] ||= begin
                                               key = user_workspace_filters_memcache_key(user)
                                               @_memcache_keys_cache ||= {}
                                               @_memcache_keys_cache[key] ||= MemcacheKeys.fetch(key) do
                                                 msp_user_workspace_filters(user).select do |filter|
                                                   ::Account.current.workspaces_from_cache_by_display_ids.key?(filter.workspace_id)
                                                 end
                                               end
                                             end
        end

        def msp_user_workspace_filters(user)
          ws_ids = user.user_workspaces(:manage_workspaces).map(&:display_id)

          joins("JOIN admin_user_accesses acc ON acc.account_id = wf_filters.account_id AND
                  acc.accessible_id = wf_filters.id AND acc.accessible_type = 'Wf::Filter'
                  LEFT JOIN agent_groups ON acc.group_id = agent_groups.group_id AND acc.account_id = agent_groups.account_id")
            .includes(:accessibles)
            .where([
              "(acc.visibility = ? AND wf_filters.workspace_id IN (?)) OR acc.visibility = ? OR agent_groups.user_id = ? OR (acc.visibility = ? AND acc.user_id = ?)",
              Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:workspace_agents], ws_ids,
              Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:all_agents], user.id,
              Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:only_me], user.id
            ])
            .order('created_at desc')
            .to_a
        end

        def user_workspace_filters_memcache_key(user, account = ::Account.current)
          MemcacheKeys.multi_key(:user_workspace_filters, account.id, user.id)
        end
      end

      module InstanceMethods
        def clear_cache
          acc = ::Account.current || account
          acc.agents_from_cache.each do |agent|
            delete_key(agent, acc)
          end
        end

        def clear_cache_on_create_and_delete
          acc = ::Account.current || account
          filter_accessible = visibility.nil? ? cached_accessible : visibility

          case filter_accessible[:visibility].to_i
          when Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:only_me]
            delete_key(::User.current, acc)
          when Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:group_agents]
            acc.groups_from_cache
              .detect { |group| group.id == filter_accessible[:group_id].to_i }
              &.agents
              &.each { |user| delete_key(user, acc) }
          else
            clear_cache
          end
        end

        def delete_key(user, acc)
          key = user_workspace_filters_memcache_key(user, acc)
          MemcacheKeys.delete_from_cache(key)
        end

        def user_workspace_filters_memcache_key(user, account = ::Account.current)
          MemcacheKeys.multi_key(:user_workspace_filters, account.id, user.id)
        end

        def group_updation_clear_cache(acc = ::Account.current)
          filter_models = %w(workspace)
          model_clear_cache(:filters, filter_models, acc)
        end
        alias_method :clear_filters_cache, :group_updation_clear_cache
      end

      private

      def model_clear_cache(type, models, acc)
        models.each do |mod|
          MemcacheKeys.delete_from_cache(send("user_#{mod}_#{type}_memcache_key", user, acc))
        end
      end
    end
  end
end

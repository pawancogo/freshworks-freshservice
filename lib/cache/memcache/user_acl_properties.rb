# frozen_string_literal: true

module Cache
  module Memcache
    module UserAclProperties
      USER_ACL_CACHE_EXPIRY = 24.hours.to_i

      def user_acl_properties_from_cache
        @user_acl_properties_from_cache ||= begin
          key = MemcacheKeys.multi_key(:user_acl_properties, account_id, id)
          MemcacheKeys.fetch(key, USER_ACL_CACHE_EXPIRY) do
            build_user_acl_properties
          end
        end
      end

      def clear_user_acl_properties_cache
        key = MemcacheKeys.multi_key(:user_acl_properties, account_id, id)
        MemcacheKeys.delete_from_cache(key)
        remove_instance_variable(:@user_acl_properties_from_cache) if defined?(@user_acl_properties_from_cache)
      end

      # Clear user ACL properties cache for all users in an account.
      # Use when an account-level visibility change affects all users.
      def self.clear_all_for_account(account)
        account.all_users.ids.each do |user_id|
          key = MemcacheKeys.multi_key(:user_acl_properties, account.id, user_id)
          MemcacheKeys.delete_from_cache(key)
        end
      end

      private

      def build_user_acl_properties
        {
          requester: customer?,
          group_ids: agent_group_ids,
          department_ids: department_ids,
          requestor_groups_ids: requester_group_ids,
          workspace_ids: build_accessible_workspace_ids
        }
      end

      def active_workspace_ids
        account.workspaces.active_workspaces.pluck(:display_id)
      end

      def build_accessible_workspace_ids
        ((agent? ? permissible_workspace_ids : active_workspace_ids) << ::Workspace::GLOBAL_WORKSPACE_DISPLAY_ID).uniq
      end
    end
  end
end

# frozen_string_literal: true

module Workspaces
  class UserCacheClearHandler < ApplicationService
    def call
      current_account.all_users.where(helpdesk_agent: true).find_each(batch_size: ApiConstants::MAX_BULK_ITEMS) do |user|
        user.clear_privileged_workspaces_cache
        user.clear_workspace_privileges_from_cache
        user.clear_unaccessible_workspace_cache
        user.clear_privilege_groups_esm_cache
      end
    end
  end
end

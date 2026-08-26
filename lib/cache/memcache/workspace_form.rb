# frozen_string_literal: true
module Cache
  module Memcache
    # Workspace form cache methods.
    # This module is included in the Account model.
    # It provides methods to fetch and clear the workspace form from the cache.
    module WorkspaceForm
      include MemcacheKeys

      # Fetches the workspace form from the cache.
      # If the form is not found in the cache, it retrieves the form and includes its fields.
      # Any errors encountered during the fetch are reported to NewRelic.
      #
      # @return [Object, nil] the workspace form with included fields for the current account.
      def workspace_form_from_cache
        memoize_results('@workspace_form_from_cache') do
          key = WORKSPACE_FORM % {account_id: id}
          begin
            Rails.logger.info "WorkspaceForm:: Populating cache account: #{id}"
            MemcacheKeys.fetch(key) { workspace_form.include_fields }
          rescue => e
            NewRelic::Agent.notice_error(e.inspect)
          end
        end
      end

      # Clears the workspace form from the cache.
      def clear_workspace_form_from_cache
        key = WORKSPACE_FORM % {account_id: id}
        MemcacheKeys.delete_from_cache key
        Rails.logger.info "WorkspaceForm:: cache cleared for account: #{id}"
        remove_instance_variable(:@workspace_form_from_cache) if defined?(@workspace_form_from_cache)
      end
    end
  end
end

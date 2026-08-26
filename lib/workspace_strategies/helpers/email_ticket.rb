# frozen_string_literal: true

module WorkspaceStrategies
  module Helpers
    module EmailTicket
      extend FreshserviceSdk::WorkspaceStrategies::Helpers::Base
      extend self

      private
      def allowed_keys
        @allowed_keys ||= %i[global_context? validate_from_email_domain? validate_belongs_to_workspace? assign_user_to_workspace? set_ticket_value_for_message_id get_ticket_details_from_redis check_duplicate_email? mark_email should_add_ws_identifier? can_add_multi_email_within_ws_note? default_workspace reset_ws?].freeze
      end

      def msp_global_context?(current_context:)
        current_context.global?
      end

      def msp_set_ticket_value_for_message_id(account:, ticket_key:, ticket_list:, latest_msg_id:, **_unused_kwargs)
        ticket_list = Array(ticket_list) unless ticket_list.is_a?(Array)
        redis_key = Redis::RedisKeys.multi_key(:email_ticket_id, account.id, ticket_key)
        redis_value = "#{ticket_list.first}:#{latest_msg_id}"
        BaseRedis.set_key_and_expiry(redis_key, redis_value, 86400 * 7)
      end

      # Sets the ticket value for a message ID in Redis for ITSM email threading.
      # Stores both account-level and workspace-level mappings for the given ticket(s) and message ID.
      #
      # When the flag is turned on, both v1 (account-level) and v2 (workspace-level) mappings are maintained,
      # so that the v1 mapping can be used when the flag is disabled for backward compatibility.
      #
      # The Redis value format is:
      #   - Account-level: "ticket_id:latest_msg_id"
      #   - Workspace-level: "t1,t2,...,tn:latest_msg_id" (comma-separated ticket IDs with the latest message ID)
      #
      # @param acc_level_thread [Boolean] Whether to store only the account-level mapping (true) or both account and workspace (false).
      def itsm_set_ticket_value_for_message_id(account:, ticket_key:, ticket_list:, latest_msg_id:, workspace_id:, acc_level_thread:)
        ticket_list = Array(ticket_list) unless ticket_list.is_a?(Array)
        acc_level_redis_value = "#{ticket_list.first}:#{latest_msg_id}"
        ws_level_redis_value = ticket_list.map { |ticket_id| ticket_id }.join(',') + ":#{latest_msg_id}"
        ws_context_key = Redis::RedisKeys.multi_key(:email_ticket_id_workspace, account.id, ticket_key)
        acc_context_key = Redis::RedisKeys.multi_key(:email_ticket_id, account.id, ticket_key)
        if acc_level_thread || !Account.current.esm_ws_email_collab_v1?
          BaseRedis.set_key_and_expiry(acc_context_key, acc_level_redis_value, 86400 * 7)
        else
          BaseRedis.set_key_and_expiry(acc_context_key, acc_level_redis_value, 86400 * 7) # v1 mapping for backward compatibility and flag management
          BaseRedis.save_full_hash_in_key_with_expiry(ws_context_key, { workspace_id.to_s => ws_level_redis_value }, 86400 * 7) # v2 mapping
        end
      end

      def msp_get_ticket_details_from_redis(account:, message_id:)
        key = Redis::RedisKeys.multi_key(:email_ticket_id, account.id, message_id)
        value = BaseRedis.get_key(key)
        value ? { 'default' => value } : {}
      end

      # Retrieves ticket details from Redis for a given message ID in an ITSM (workspace-aware) context.
      #
      # If the esm_ws_email_collab_v1 flag is enabled, it first attempts to fetch the workspace-level mapping.
      # If not found, or if the flag is disabled, it falls back to the account-level mapping.
      #
      # @param account [Account] The account context for the lookup.
      # @param message_id [String] The message ID to look up.
      # @return [Hash] A hash mapping workspace IDs (or 'default') to ticket info strings. Returns an empty hash if no mapping is found.
      def itsm_get_ticket_details_from_redis(account:, message_id:)
        ws_context_key = Redis::RedisKeys.multi_key(:email_ticket_id_workspace, account.id, message_id)
        acc_context_key = Redis::RedisKeys.multi_key(:email_ticket_id, account.id, message_id)
        if Account.current.esm_ws_email_collab_v1?
          value = BaseRedis.get_full_hash(ws_context_key)
          return value if value.present?
        end
        value = BaseRedis.get_key(acc_context_key)
        value ? { 'default' => value } : {}
      end

      def msp_check_duplicate_email?(from:, subject:, to_emails:, message_id:, type: nil, email_handler_object:)
        email_handler_object.duplicate_email_account_context?(from, to_emails, subject, message_id, type)
      end

      def itsm_check_duplicate_email?(from:, subject:, to_emails:, message_id:, type: nil, email_handler_object:, **_unused_kwargs)
        if Account.current.esm_ws_email_collab_v1?
          email_handler_object.duplicate_email_account_context?(from, to_emails, subject, message_id, type) ||
            email_handler_object.check_or_store_duplicate_email_ws_context(from, subject, message_id, type)
        else
          email_handler_object.duplicate_email_account_context?(from, to_emails, subject, message_id, type)
        end
      end

      def msp_mark_email(from:, to:, subject:, message_id:, type: nil, email_handler_object:)
        email_handler_object.mark_email_account_context(from, to, subject, message_id, type)
      end

      def itsm_mark_email(from:, to:, subject:, message_id:, type: nil, email_handler_object:)
        if Account.current.esm_ws_email_collab_v1?
          email_handler_object.mark_email_ws_context(from, subject, message_id, type)
        else
          email_handler_object.mark_email_account_context(from, to, subject, message_id, type)
        end
      end

      def itsm_global_context?(current_context:)
        false
      end

      def msp_validate_from_email_domain?
        true
      end

      def itsm_validate_from_email_domain?
        false
      end

      def msp_validate_belongs_to_workspace?(workspace:)
        !workspace.global?
      end

      def itsm_validate_belongs_to_workspace?(workspace:)
        false
      end

      def msp_assign_user_to_workspace?
        true
      end

      def itsm_assign_user_to_workspace?
        false
      end

      def msp_should_add_ws_identifier?(mod:)
        false
      end

      def itsm_should_add_ws_identifier?(mod:)
        return false unless Account.current.esm_ws_email_collab_v1?
        return false unless mod.is_a?(Helpdesk::Ticket)
        return true unless mod.header_info[:message_ids] # should always add for portal tickets
        parent_message_id = mod.header_info[:message_ids].first
        redis_ticket_hash = itsm_get_ticket_details_from_redis(account: mod.account, message_id: parent_message_id) || {}
        !redis_ticket_hash.key?('default')
      end

      def msp_can_add_multi_email_within_ws_note?
        false
      end

      def itsm_can_add_multi_email_within_ws_note?
        Account.current.esm_ws_email_collab_v1?
      end

      def itsm_default_workspace
        ::Workspace.primary_workspace
      end

      def msp_default_workspace
        Client.msp_client
      end

      def itsm_reset_ws?(_user, _workspace)
        false
      end

      # We need not reset workspace if existing workspace is same as the new user workspace.
      def msp_reset_ws?(user, workspace)
        user.client.present? && user.client.display_id != workspace.display_id
      end
    end
  end
end

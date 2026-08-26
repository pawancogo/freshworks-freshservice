# frozen_string_literal: true

module WorkspaceStrategies
  module Helpers
    module EmailConfig
      extend FreshserviceSdk::WorkspaceStrategies::Helpers::Base
      extend self

      private

      def allowed_keys
        @allowed_keys ||= %i(reply_email_config).freeze
      end

      # itsm/msp reply_email_config - we can use the same method for other entities(PCR).
      def itsm_reply_email_config(entity)
        entity.email_config || entity.workspace.primary_email_config
      end

      def msp_reply_email_config(entity)
        # Priority 1: Ticket-level email config (highest priority)
        return entity.email_config if entity.email_config

        workspace = entity.workspace
        return nil unless workspace

        # Priority 2: Local workspace primary email config
        local_primary = workspace.primary_email_config
        return local_primary if local_primary

        # Priority 3: Global workspace primary email config (fallback for MSP mode)
        global_workspace = ::Account.current.global_workspace_from_cache
        global_primary = global_workspace&.primary_email_config
        return global_primary if global_primary

        # Priority 4: Account primary email config (final fallback)
        ::Account.current.primary_email_config
      end
    end
  end
end

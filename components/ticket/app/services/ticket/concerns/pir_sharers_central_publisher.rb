# frozen_string_literal: true

module Ticket
  module Concerns
    # Shared concern for publishing PIR sharer activities to central
    # Used by PirSharingService, PirRevokeService, and PirRevokeAllService
    module PirSharersCentralPublisher
      extend ActiveSupport::Concern

      private

      # Publishes grouped activity for sharer changes to central
      # @param model_changes [Hash] The changes to publish (e.g., { pir_sharers: { added: [...] } })
      # @param action [String] The action name for logging (e.g., 'share', 'revoke', 'revoke_all')
      # @param count [Integer] The number of users affected (for error reporting)
      def publish_sharer_activity(model_changes:, action:, count:)
        @pir.sync_with_central(model_changes)
      rescue => e
        Rails.logger.error(
          "PIR Sharers Central Publish Error | PIR ID: #{@pir.id} | Action: #{action} | " \
          "Error: #{e.message} | Backtrace: #{e.backtrace.first(5).join("\n")}"
        )
        NewRelic::Agent.notice_error(e, { pir_id: @pir.id, action: action, count: count })
      end
    end
  end
end

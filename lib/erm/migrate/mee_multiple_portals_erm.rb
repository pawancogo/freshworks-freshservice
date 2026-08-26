# frozen_string_literal: true

module Erm
  module Migrate
    class MeeMultiplePortalsErm
      def self.post_execute!(args = {})
        begin
          account = Account.current
          return true unless account
          Rails.logger.info("[MeeMultiplePortalsErm] Starting account-level config → portal config migration for account #{account.id} (mode: #{account.mode})")
          migrate_account_configs_to_portals(account)
          Rails.logger.info("[MeeMultiplePortalsErm] Completed account-level config → portal config migration for account #{account.id}")
          true
        rescue StandardError => e
          Rails.logger.error("[MeeMultiplePortalsErm] Account-level config → portal config migration failed for account #{account.id}: #{e.message}")
          false
        end
      end

      private

      def self.migrate_account_configs_to_portals(account)
        config = portal_config(account)
        account.portals.each do |portal|
          portal.update_columns(configs: config)
        end
      end

      def self.portal_config(account)
        feature_keys = %i[
            signup_link
            anonymous_tickets
            open_solutions
            auto_suggest_solutions
            portal_requester_search
            request_for_change
        ]

        config = feature_keys.index_with { |feature| account.features_included?(feature) }

        config[:change_request_group_ids] = account.account_additional_settings_from_cache.additional_settings[:change_request_group_ids] || []

        config
      end
    end
  end
end

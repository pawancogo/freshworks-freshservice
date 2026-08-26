# frozen_string_literal: true

module Freddy
  module Central
    module CopilotFeatureHandlers
      class TicketFieldSuggester < Base
        def call(action:)
          return unless account.tfs_unification?
          action = action.to_sym
          return unless dispatch_allowed?(action)
          PushToCentral.new(account: account, user: User.current).dispatch_feature_event(
            action: action,
            feature_name: CopilotConstants::CENTRAL_FEATURE_MAPPING[:ticket_field_suggester],
            enabled: action != :destroy && FreddyConfigs.ticket_field_suggester_enabled?
          )
        end

        private

        def dispatch_allowed?(action)
          action == :destroy || account.freddy_copilot_addon? || account.freddy_migration_enterprise_addon?
        end
      end
    end
  end
end

# frozen_string_literal: true

module Freddy
  module Central
    module CopilotFeatureHandlers
      class SimilarIncidentSuggester < Base
        PARAM_KEYS = %i[similar_incident_suggester].freeze

        def self.param_keys
          PARAM_KEYS
        end

        # :call skips addon check for destroy events - the addon would have already been deleted when after_destroy invokes it.
        def call(action:)
          return unless dispatch_allowed?(action.to_sym)

          PushToCentral.new(account: account, user: User.current).dispatch_feature_event(**event_params(action))
          Rails.logger.info("[CopilotFeatureHandlers:SimilarIncidentSuggester] feature event pushed action=#{action} account_id=#{account.id}")
        end

        private

        def dispatch_allowed?(action)
          action == :destroy || account.freddy_copilot_addon? || account.freddy_migration_enterprise_addon?
        end

        def event_params(action)
          {
            action: action,
            feature_name: CopilotConstants::CENTRAL_FEATURE_MAPPING[:similar_incident_suggester],
            enabled: action.to_sym != :destroy && FreddyConfigs.similar_incident_suggester_enabled?,
            meta: meta
          }
        end

        def meta
          {
            event_info: {
              geo_limitation_consent: FreddyConfigs.geo_limitation_consent?
            },
            changes: {},
            associations: {}
          }
        end
      end
    end
  end
end

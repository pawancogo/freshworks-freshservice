# frozen_string_literal: true

module Karafka
  module Freddy
    class StsOnboardingService < ApplicationService
      ONBOARD_ACTION = 'onboard'

      def initialize(event:, payload:)
        @event = event
        @payload = payload
      end

      def call
        return unless Account.current
        return unless onboard_action?

        Rails.logger.info("[StsOnboardingService] received training completion event account_id=#{Account.current.id} event=#{@event}")
        persist_sts_onboarded
      end

      private

      def onboard_action?
        @payload.with_indifferent_access[:action].to_s == ONBOARD_ACTION
      end

      def persist_sts_onboarded
        pi_config = FreddyConfigs.predictive_intelligence_config.deep_dup
        pi_config['ticket_response_suggestion'] ||= {}
        pi_config['ticket_response_suggestion']['similar_incidents'] ||= {}
        pi_config['ticket_response_suggestion']['similar_incidents']['sts_onboarded'] = true
        Config.predictive_intelligence = pi_config
      end
    end
  end
end

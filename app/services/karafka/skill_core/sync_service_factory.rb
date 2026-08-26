# frozen_string_literal: true

module Karafka
  module SkillCore
    class SyncServiceFactory
      EVENT_SERVICE_MAP = {
        'skill_create' => 'SetTicketSkillService',
        'irp_agent_update' => 'AgentCentralPushService',
        'onboarding_status' => 'OnboardingStatusService',
        'skill_create_migration' => 'MigrationService',
        'computation_complete' => 'OnboardingStatusService'
      }.freeze

      def self.build(event:, payload:)
        class_name = EVENT_SERVICE_MAP[event]
        service_class = "Karafka::SkillCore::#{class_name}".safe_constantize
        service_class.new(event: event, payload: payload)
      end
    end
  end
end

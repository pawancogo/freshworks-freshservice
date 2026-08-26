# frozen_string_literal: true

module Karafka
  module SkillCore
    class OnboardingStatusService < SyncService
      VALID_STATUSES = %w[eligible migrated computation_complete].freeze

      def call
        Rails.logger.warn "[SkillRouting]: Invalid payload for account #{Account.current.id} - Payload: #{payload.inspect}" and return unless valid_payload?

        update_skill_config
      end

      private

      def valid_payload?
        payload.is_a?(Hash) && payload['status'].present? && VALID_STATUSES.include?(payload['status'])
      end

      def update_skill_config
        status = payload['status']
        skill_config = FreddyConfigs::agent_skills_config

        case status
        when 'eligible'
          skill_config['eligible'] = true
        when 'migrated'
          skill_config['is_migration_done'] = true
        when 'computation_complete'
          skill_config['is_computation_done'] = true
        end

        update_config(skill_config)
        Rails.logger.info "[SkillRouting]: Updated skill config #{status}=true for account #{Account.current.id} with config : #{skill_config.inspect}"
      rescue StandardError => e
        Rails.logger.error "[SkillRouting]: Error updating skill config for account #{Account.current.id}: #{e.message}"
      end

      def update_config(new_config)
        ::Config.skill = new_config
      end
    end
  end
end

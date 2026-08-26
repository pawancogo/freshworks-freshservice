# frozen_string_literal: true
module SkillCore
  module AgentSkillsHelper
    def self.get_agent_skills_config_state
      skill_config = FreddyConfigs::agent_skills_config

      return Constants::CONFIG_STATE_COMPLETED if completed_config_state?(skill_config)
      return Constants::CONFIG_STATE_IN_PROGRESS if skill_config[:eligible]

      Constants::CONFIG_STATE_NOT_ELIGIBLE
    end

    def self.completed_config_state?(skill_config)
      skill_config[:eligible] && skill_config[:is_migration_done] && skill_config[:is_computation_done]
    end
  end
end

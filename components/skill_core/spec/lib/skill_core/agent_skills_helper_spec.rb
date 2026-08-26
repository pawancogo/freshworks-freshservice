# frozen_string_literal: true

require 'spec_helper'

RSpec.describe SkillCore::AgentSkillsHelper, type: :helper do
  describe '.get_agent_skills_config_state' do
    it 'returns CONFIG_STATE_COMPLETED when completed' do
      allow(FreddyConfigs).to receive(:agent_skills_config).and_return({ eligible: true, is_migration_done: true, is_computation_done: true })
      expect(described_class.get_agent_skills_config_state).to eq(SkillCore::Constants::CONFIG_STATE_COMPLETED)
    end

    it 'returns CONFIG_STATE_IN_PROGRESS when eligible but not completed' do
      allow(FreddyConfigs).to receive(:agent_skills_config).and_return({ eligible: true, is_migration_done: false, is_computation_done: false })
      expect(described_class.get_agent_skills_config_state).to eq(SkillCore::Constants::CONFIG_STATE_IN_PROGRESS)
    end

    it 'returns CONFIG_STATE_NOT_ELIGIBLE when not eligible' do
      allow(FreddyConfigs).to receive(:agent_skills_config).and_return({ eligible: false })
      expect(described_class.get_agent_skills_config_state).to eq(SkillCore::Constants::CONFIG_STATE_NOT_ELIGIBLE)
    end
  end
end

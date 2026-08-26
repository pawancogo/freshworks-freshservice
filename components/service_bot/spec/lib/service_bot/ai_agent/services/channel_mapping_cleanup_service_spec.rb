# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::AiAgent::Services::ChannelMappingCleanupService, type: :unit do
  def create_mapping(options = {})
    mapping = AiAgentChannelMapping.new({
      account_id: @account.id,
      ai_agent_id: 1,
      channel: :SLACK,
      channel_instance_id: 'WS123'
    }.merge(options))
    mapping.save(validate: false)
    mapping
  end

  before do
    allow(ServiceBot::AiAgent::Services::TestingConfigService).to receive(:new).and_return(
      instance_double(ServiceBot::AiAgent::Services::TestingConfigService, cancel_activation_reminder: true)
    )
    allow(AiAgentChannelMapping).to receive(:clear_active_agent_channel_instance_mapping_from_cache)
  end

  describe '#call with channel_instance_id (specific instance cleanup)' do
    let!(:slack_mapping) { create_mapping(channel: :SLACK, channel_instance_id: 'WS123', ai_agent_id: 1, status: :active) }
    let!(:slack_mapping2) { create_mapping(channel: :SLACK, channel_instance_id: 'WS123', ai_agent_id: 2, status: :draft) }
    let!(:other_workspace) { create_mapping(channel: :SLACK, channel_instance_id: 'WS999', ai_agent_id: 1, status: :active) }
    let!(:teams_mapping) { create_mapping(channel: :MS_TEAMS, channel_instance_id: 'WS123', ai_agent_id: 1, status: :active) }

    it 'destroys all mappings for the given channel and instance' do
      described_class.new(channel_type: :SLACK, channel_instance_id: 'WS123').call
      expect(AiAgentChannelMapping.find_by(id: slack_mapping.id)).to be_nil
      expect(AiAgentChannelMapping.find_by(id: slack_mapping2.id)).to be_nil
    end

    it 'does not destroy mappings for other channel instances' do
      described_class.new(channel_type: :SLACK, channel_instance_id: 'WS123').call
      expect(AiAgentChannelMapping.find_by(id: other_workspace.id)).to be_present
    end

    it 'does not destroy mappings for other channel types' do
      described_class.new(channel_type: :SLACK, channel_instance_id: 'WS123').call
      expect(AiAgentChannelMapping.find_by(id: teams_mapping.id)).to be_present
    end

    it 'clears cache for each mapping' do
      expect(AiAgentChannelMapping).to receive(:clear_active_agent_channel_instance_mapping_from_cache).with(@account.id, 'SLACK', 'WS123').at_least(:twice)
      described_class.new(channel_type: :SLACK, channel_instance_id: 'WS123').call
    end

    it 'cancels activation reminder for mappings with testing_mode enabled' do
      slack_mapping.update_column(:additional_settings, { testing_mode: true })
      testing_service = instance_double(ServiceBot::AiAgent::Services::TestingConfigService)
      allow(ServiceBot::AiAgent::Services::TestingConfigService).to receive(:new).with(
        channel_type: 'SLACK', channel_instance_id: 'WS123', ai_agent_id: slack_mapping.ai_agent_id
      ).and_return(testing_service)
      expect(testing_service).to receive(:cancel_activation_reminder)
      described_class.new(channel_type: :SLACK, channel_instance_id: 'WS123').call
    end

    it 'does not fail when no mappings exist' do
      expect { described_class.new(channel_type: :SLACK, channel_instance_id: 'NONEXISTENT').call }.not_to raise_error
    end

    it 'logs the cleanup' do
      expect(Rails.logger).to receive(:info).with(a_string_including('AiAgentChannelMappings cleaned up'))
      described_class.new(channel_type: :SLACK, channel_instance_id: 'WS123').call
    end

    it 'logs and continues when mapping.destroy! raises' do
      allow_any_instance_of(AiAgentChannelMapping).to receive(:destroy!).and_raise(
        StandardError, 'destroy failed'
      )
      expect(Rails.logger).to receive(:error).with(
        a_string_including('Failed to cleanup AiAgentChannelMapping on uninstall')
      ).at_least(:once)
      expect(Rails.logger).to receive(:info).with(
        a_string_including('AiAgentChannelMappings cleaned up')
      )
      described_class.new(channel_type: :SLACK, channel_instance_id: 'WS123').call
    end

    it 'logs and continues when clear_active_agent_channel_instance_mapping_from_cache raises' do
      allow(AiAgentChannelMapping).to receive(:clear_active_agent_channel_instance_mapping_from_cache)
        .and_raise(StandardError, 'cache failed')
      allow(Rails.logger).to receive(:error)
      allow(Rails.logger).to receive(:info)

      described_class.new(channel_type: :SLACK, channel_instance_id: 'WS123').call

      expect(Rails.logger).to have_received(:error).with(
        a_string_including('Failed to clear cache during channel uninstall cleanup')
      ).at_least(:once)
      expect(Rails.logger).to have_received(:info).with(
        a_string_including('AiAgentChannelMappings cleaned up')
      )
    end

    it 'logs and continues when cancel_activation_reminder raises' do
      slack_mapping.update_column(:additional_settings, { testing_mode: true })
      testing_service = instance_double(ServiceBot::AiAgent::Services::TestingConfigService)
      allow(ServiceBot::AiAgent::Services::TestingConfigService).to receive(:new).and_return(testing_service)
      allow(testing_service).to receive(:cancel_activation_reminder)
        .and_raise(StandardError, 'reminder failed')
      expect(Rails.logger).to receive(:error).with(
        a_string_including('Failed to cancel activation reminder during channel uninstall cleanup')
      ).at_least(:once)
      expect(Rails.logger).to receive(:info).with(
        a_string_including('AiAgentChannelMappings cleaned up')
      )
      described_class.new(channel_type: :SLACK, channel_instance_id: 'WS123').call
    end
  end

  describe '#call without channel_instance_id (all-channel cleanup)' do
    let!(:slack_mapping1) { create_mapping(channel: :SLACK, channel_instance_id: 'WS1', ai_agent_id: 1, status: :active) }
    let!(:slack_mapping2) { create_mapping(channel: :SLACK, channel_instance_id: 'WS2', ai_agent_id: 2, status: :draft) }
    let!(:teams_mapping) { create_mapping(channel: :MS_TEAMS, channel_instance_id: 'T1', ai_agent_id: 1, status: :active) }

    it 'destroys all mappings for the given channel type' do
      described_class.new(channel_type: :SLACK).call
      expect(AiAgentChannelMapping.by_channel(:SLACK).count).to eq(0)
    end

    it 'does not destroy mappings for other channel types' do
      described_class.new(channel_type: :SLACK).call
      expect(AiAgentChannelMapping.find_by(id: teams_mapping.id)).to be_present
    end

    it 'does not fail when no mappings exist' do
      expect { described_class.new(channel_type: :support_portal).call }.not_to raise_error
    end
  end
end

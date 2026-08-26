# frozen_string_literal: true

require 'spec_helper'

RSpec.describe AiAgent, type: :model do
  let(:account) { @account }
  let(:valid_attributes) do
    { account_id: account.id, agent_id: 1, name: 'Test Agent' }
  end
  let(:agent) { described_class.new(valid_attributes) }

  before_all do
    @account = Account.current
  end

  describe 'associations' do
    it { is_expected.to belong_to(:account) }
  end

  describe 'validations' do
    it { is_expected.to validate_presence_of(:account_id) }
    it { is_expected.to validate_presence_of(:agent_id) }
    it { is_expected.to validate_presence_of(:name) }

    describe 'agent_id uniqueness' do
      it 'validates uniqueness scoped to account_id' do
        described_class.create!(valid_attributes)
        duplicate_agent = described_class.new(valid_attributes)

        duplicate_agent.valid?
        expect(duplicate_agent.errors[:agent_id]).to be_present
      end
    end
  end

  describe 'enums' do
    describe 'agent_type' do
      it 'maps chat to 1' do
        expect(described_class.agent_types).to eq('chat' => 1)
      end
    end

    describe 'status' do
      it 'maps active to 1, inactive to 2, suspended to 3, disabled to 4' do
        expect(described_class.statuses).to eq(
          'active' => 1,
          'inactive' => 2,
          'suspended' => 3,
          'disabled' => 4
        )
      end

      it 'provides predicate methods' do
        agent.status = :active
        expect(agent).to be_status_active

        agent.status = :suspended
        expect(agent).to be_status_suspended
      end
    end

    describe 'usage_state' do
      it 'maps active to 1 and suspended to 2' do
        expect(described_class.usage_states).to eq('active' => 1, 'suspended' => 2)
      end

      it 'provides predicate methods' do
        agent.usage_state = :active
        expect(agent).to be_usage_state_active

        agent.usage_state = :suspended
        expect(agent).to be_usage_state_suspended
      end
    end
  end

  describe 'constants' do
    it 'defines DEFAULT_LANGUAGE as en' do
      expect(described_class::DEFAULT_LANGUAGE).to eq('en')
    end
  end

  describe 'scopes' do
    describe '.active' do
      it 'returns an ActiveRecord relation' do
        expect(described_class.active).to be_a(ActiveRecord::Relation)
      end

      it 'returns only agents with status active' do
        active_agent = described_class.create!(valid_attributes.merge(status: :active))
        inactive_agent = described_class.create!(valid_attributes.merge(agent_id: 2, status: :inactive))

        expect(described_class.active).to include(active_agent)
        expect(described_class.active).not_to include(inactive_agent)
      end
    end

    describe '.by_agent_id' do
      it 'returns an ActiveRecord relation' do
        expect(described_class.by_agent_id(123)).to be_a(ActiveRecord::Relation)
      end

      it 'filters by agent_id' do
        agent1 = described_class.create!(valid_attributes.merge(agent_id: 100))
        agent2 = described_class.create!(valid_attributes.merge(agent_id: 200))

        result = described_class.by_agent_id(100)
        expect(result).to include(agent1)
        expect(result).not_to include(agent2)
      end
    end

    describe '.deployed_on_channel' do
      let(:portal) { account.main_portal }
      let(:agent1) { described_class.create!(valid_attributes.merge(agent_id: 100, status: :active)) }
      let(:agent2) { described_class.create!(valid_attributes.merge(agent_id: 200, status: :active)) }

      it 'returns agents with active channel mappings' do
        AiAgentChannelMapping.create!(
          account_id: account.id,
          ai_agent_id: agent1.id,
          channel: :support_portal,
          channel_instance_id: portal.id.to_s,
          status: :active
        )

        result = described_class.deployed_on_channel(:support_portal, portal.id.to_s)
        expect(result).to include(agent1)
      end

      it 'excludes agents with draft channel mappings' do
        AiAgentChannelMapping.create!(
          account_id: account.id,
          ai_agent_id: agent1.id,
          channel: :support_portal,
          channel_instance_id: portal.id.to_s,
          status: :draft
        )

        result = described_class.deployed_on_channel(:support_portal, portal.id.to_s)
        expect(result).not_to include(agent1)
      end

      it 'excludes agents with mappings on different channel instances' do
        AiAgentChannelMapping.create!(
          account_id: account.id,
          ai_agent_id: agent1.id,
          channel: :support_portal,
          channel_instance_id: '999',
          status: :active
        )

        result = described_class.deployed_on_channel(:support_portal, portal.id.to_s)
        expect(result).not_to include(agent1)
      end

      it 'excludes inactive agents even with active mappings' do
        inactive_agent = described_class.create!(valid_attributes.merge(agent_id: 300, status: :inactive))
        AiAgentChannelMapping.create!(
          account_id: account.id,
          ai_agent_id: inactive_agent.id,
          channel: :support_portal,
          channel_instance_id: portal.id.to_s,
          status: :active
        )

        result = described_class.deployed_on_channel(:support_portal, portal.id.to_s)
        expect(result).not_to include(inactive_agent)
      end
    end
  end

  describe 'callbacks' do
    describe 'after_commit cache: clear_channel_mappings_from_cache' do
      let(:portal) { account.main_portal }
      let(:ai_agent) { described_class.create!(valid_attributes.merge(agent_id: 888_001, status: :active)) }

      before do
        AiAgentChannelMapping.create!(
          account_id: account.id,
          ai_agent_id: ai_agent.id,
          channel: :support_portal,
          channel_instance_id: portal.id.to_s,
          status: :active
        )
      end

      # Classification: High | Type: Happy Path | Scenario: destroying an AI agent clears memcache entries for its channel mappings
      # Impact: prevents routing to a deleted agent’s cached channel instance mapping (stale Agent Studio / VA resolution)
      it 'on destroy, clears cache for each mapping using channel name from the record' do
        expect(AiAgentChannelMapping).to receive(:clear_active_agent_channel_instance_mapping_from_cache).with(
          account.id,
          'support_portal',
          portal.id.to_s
        )
        ai_agent.destroy!
      end

      # Classification: Medium | Type: Happy Path | Scenario: updating any attribute clears channel mapping cache
      # Impact: memcache stays consistent with agent changes (name, config, etc.)
      it 'on update, clears when only non-status attributes change' do
        expect(AiAgentChannelMapping).to receive(:clear_active_agent_channel_instance_mapping_from_cache).with(
          account.id,
          'support_portal',
          portal.id.to_s
        )
        ai_agent.update!(name: 'Renamed agent')
      end

      # Classification: High | Type: Happy Path | Scenario: changing agent status invalidates channel mapping cache
      # Impact: ensures active/inactive transitions immediately refresh which agent is resolved for a channel instance
      # Twice: status_deactivated? runs deactivate_channel_mappings! → mapping update triggers mapping’s
      # after_commit cache clear; then AiAgent’s after_commit clear_channel_mappings_from_cache clears again.
      it 'on update, clears when status changes' do
        expect(AiAgentChannelMapping).to receive(:clear_active_agent_channel_instance_mapping_from_cache).with(
          account.id,
          'support_portal',
          portal.id.to_s
        ).twice
        ai_agent.update!(status: :inactive)
      end
    end

    describe 'before_validation :set_defaults' do
      context 'status' do
        it 'defaults to active when nil' do
          agent.status = nil
          agent.valid?
          expect(agent.status).to eq('active')
        end

        it 'preserves existing value' do
          agent.status = :inactive
          agent.valid?
          expect(agent.status).to eq('inactive')
        end
      end

      context 'usage_state' do
        it 'defaults to active when nil' do
          agent.usage_state = nil
          agent.valid?
          expect(agent.usage_state).to eq('active')
        end

        it 'preserves existing value' do
          agent.usage_state = :suspended
          agent.valid?
          expect(agent.usage_state).to eq('suspended')
        end
      end

      context 'agent_type' do
        it 'defaults to chat when nil' do
          agent.agent_type = nil
          agent.valid?
          expect(agent.agent_type).to eq('chat')
        end
      end

      context 'primary_language in additional_properties' do
        it 'defaults to en when not present' do
          agent[:additional_properties] = {}
          agent.valid?
          expect(agent.additional_properties[:primary_language]).to eq('en')
        end

        it 'preserves existing value' do
          agent[:additional_properties] = { 'primary_language' => 'es' }
          agent.valid?
          expect(agent.additional_properties[:primary_language]).to eq('es')
        end

        it 'adds primary_language when additional_properties is nil' do
          agent[:additional_properties] = nil
          agent.valid?
          expect(agent.additional_properties[:primary_language]).to eq('en')
        end
      end
    end
  end

  describe '#additional_properties' do
    it 'returns empty hash with indifferent access when nil' do
      agent[:additional_properties] = nil
      result = agent.additional_properties

      expect(result).to eq({})
      expect(result).to be_a(ActiveSupport::HashWithIndifferentAccess)
    end

    it 'allows symbol and string key access' do
      agent[:additional_properties] = { 'cortex_id' => 123 }

      expect(agent.additional_properties[:cortex_id]).to eq(123)
      expect(agent.additional_properties['cortex_id']).to eq(123)
    end
  end

  describe '#additional_properties=' do
    before do
      agent[:additional_properties] = { 'key1' => 'value1', 'nested' => { 'a' => 1 } }
    end

    it 'deep merges new properties with existing ones' do
      agent.additional_properties = { 'key2' => 'value2', 'nested' => { 'b' => 2 } }

      expect(agent.additional_properties).to include('key1' => 'value1', 'key2' => 'value2')
      expect(agent.additional_properties['nested']).to eq({ 'a' => 1, 'b' => 2 })
    end

    it 'preserves existing properties when given nil' do
      agent.additional_properties = nil
      expect(agent.additional_properties['key1']).to eq('value1')
    end

    it 'handles empty hash' do
      agent.additional_properties = {}
      expect(agent.additional_properties['key1']).to eq('value1')
    end
  end

  describe 'after_commit :deactivate_channel_mappings!' do
    let(:portal) { account.main_portal }
    let!(:active_agent) { described_class.create!(valid_attributes.merge(agent_id: 500, status: :active)) }

    let!(:active_mapping) do
      AiAgentChannelMapping.create!(
        account_id: account.id,
        ai_agent_id: active_agent.id,
        channel: :support_portal,
        channel_instance_id: portal.id.to_s,
        status: :active
      )
    end

    let!(:draft_mapping) do
      AiAgentChannelMapping.create!(
        account_id: account.id,
        ai_agent_id: active_agent.id,
        channel: :support_portal,
        channel_instance_id: '999',
        status: :draft
      )
    end

    let(:whitelist_cleanup_service) { instance_double(ServiceBot::AiAgent::Services::WhitelistCleanupService, call: nil) }

    before do
      allow(ServiceBot::AiAgent::Services::TestingConfigService).to receive(:new)
        .and_return(instance_double(ServiceBot::AiAgent::Services::TestingConfigService, disable_testing_mode: nil))
      allow(ServiceBot::AiAgent::Services::WhitelistCleanupService).to receive(:new).and_return(whitelist_cleanup_service)
    end

    context 'when agent status changes from active to inactive' do
      it 'sets active channel mappings to draft' do
        active_agent.update!(status: :inactive)
        expect(active_mapping.reload.status).to eq('draft')
      end

      it 'does not change already-draft mappings' do
        active_agent.update!(status: :inactive)
        expect(draft_mapping.reload.status).to eq('draft')
      end

      it 'cleans up testing config for mappings with testing mode' do
        active_mapping.update_additional_settings(testing_mode: true)
        active_mapping.save!

        testing_service = instance_double(ServiceBot::AiAgent::Services::TestingConfigService)
        allow(ServiceBot::AiAgent::Services::TestingConfigService).to receive(:new)
          .with(channel_type: 'support_portal', channel_instance_id: portal.id.to_s, ai_agent_id: active_agent.id)
          .and_return(testing_service)
        expect(testing_service).to receive(:disable_testing_mode)

        active_agent.update!(status: :inactive)
      end

      it 'does not clean up testing config when testing mode is off' do
        expect(ServiceBot::AiAgent::Services::TestingConfigService).not_to receive(:new)
        active_agent.update!(status: :inactive)
      end
    end

    context 'when agent status changes from active to disabled' do
      it 'sets active channel mappings to draft' do
        active_agent.update!(status: :disabled)
        expect(active_mapping.reload.status).to eq('draft')
      end
    end

    context 'when a mapping fails to update' do
      let!(:second_active_mapping) do
        AiAgentChannelMapping.create!(
          account_id: account.id,
          ai_agent_id: active_agent.id,
          channel: :support_portal,
          channel_instance_id: '888',
          status: :active
        )
      end

      before do
        allow(active_mapping).to receive(:update!).and_raise(StandardError.new('db error'))
        allow(active_agent).to receive_message_chain(:ai_agent_channel_mappings, :active, :to_a)
          .and_return([active_mapping, second_active_mapping])
        allow(Rails.logger).to receive(:error)
        allow(Rails.logger).to receive(:info)
      end

      it 'logs the error for the failed mapping' do
        active_agent.send(:deactivate_channel_mappings!)
        expect(Rails.logger).to have_received(:error)
          .with(/Failed to deactivate AiAgent channel mapping:.*mapping_id=#{active_mapping.id}/)
      end

      it 'continues processing remaining mappings' do
        active_agent.send(:deactivate_channel_mappings!)
        expect(second_active_mapping.reload.status).to eq('draft')
      end
    end

    context 'when active agent has no active mappings' do
      it 'returns early without errors' do
        agent_without_mappings = described_class.create!(valid_attributes.merge(agent_id: 700, status: :active))
        expect { agent_without_mappings.update!(status: :inactive) }.not_to raise_error
        expect(agent_without_mappings.ai_agent_channel_mappings.active).to be_empty
      end
    end

    context 'when agent is created as inactive (no prior active state)' do
      it 'does not deactivate mappings' do
        new_agent = described_class.create!(valid_attributes.merge(agent_id: 600, status: :inactive))
        expect(new_agent.ai_agent_channel_mappings.active).to be_empty
      end
    end

    context 'when agent name changes but status remains active' do
      it 'does not deactivate mappings' do
        active_agent.update!(name: 'Renamed Agent')
        expect(active_mapping.reload.status).to eq('active')
      end
    end

    context 'when disable testing mode raises an error' do
      it 'does not raise and logs a descriptive error' do
        active_mapping.update_additional_settings(testing_mode: true)
        active_mapping.save!

        testing_service = instance_double(ServiceBot::AiAgent::Services::TestingConfigService)
        allow(ServiceBot::AiAgent::Services::TestingConfigService).to receive(:new)
          .with(channel_type: 'support_portal', channel_instance_id: portal.id.to_s, ai_agent_id: active_agent.id)
          .and_return(testing_service)
        allow(testing_service).to receive(:disable_testing_mode).and_raise(StandardError.new('cleanup failed'))
        allow(Rails.logger).to receive(:error)

        expect { active_agent.send(:disable_mapping_testing_config, active_mapping) }.not_to raise_error
        expect(Rails.logger).to have_received(:error)
          .with(/Failed to disable testing mode during AiAgent cleanup: agent_id=#{active_agent.agent_id} status=#{active_agent.status}/)
      end
    end

    context 'whitelist cleanup' do
      let!(:slack_mapping) do
        AiAgentChannelMapping.create!(
          account_id: account.id,
          ai_agent_id: active_agent.id,
          channel: :SLACK,
          channel_instance_id: 'WS-123',
          status: :active
        )
      end

      let!(:msteams_mapping) do
        AiAgentChannelMapping.create!(
          account_id: account.id,
          ai_agent_id: active_agent.id,
          channel: :MS_TEAMS,
          channel_instance_id: 'TENANT-9',
          status: :active
        )
      end

      it 'invokes WhitelistCleanupService for the slack mapping' do
        expect(ServiceBot::AiAgent::Services::WhitelistCleanupService).to receive(:new).with(
          channel_type: 'SLACK', channel_instance_id: 'WS-123'
        ).and_return(whitelist_cleanup_service)
        active_agent.update!(status: :inactive)
      end

      it 'invokes WhitelistCleanupService for the ms_teams mapping' do
        expect(ServiceBot::AiAgent::Services::WhitelistCleanupService).to receive(:new).with(
          channel_type: 'MS_TEAMS', channel_instance_id: 'TENANT-9'
        ).and_return(whitelist_cleanup_service)
        active_agent.update!(status: :inactive)
      end

      it 'still flips the slack mapping to draft' do
        active_agent.update!(status: :inactive)
        expect(slack_mapping.reload.status).to eq('draft')
      end

      it 'logs and continues when cleanup raises' do
        allow(whitelist_cleanup_service).to receive(:call).and_raise(StandardError.new('whitelist boom'))
        allow(Rails.logger).to receive(:error)
        expect { active_agent.update!(status: :inactive) }.not_to raise_error
        expect(Rails.logger).to have_received(:error).with(
          a_string_matching(/Failed to deactivate AiAgent channel mapping:.*whitelist boom/)
        ).at_least(:once)
      end
    end

    describe '#clear_mapping_whitelisting' do
      let(:slack_mapping) do
        AiAgentChannelMapping.create!(
          account_id: account.id,
          ai_agent_id: active_agent.id,
          channel: :SLACK,
          channel_instance_id: 'WS-XYZ',
          status: :active
        )
      end

      it 'instantiates WhitelistCleanupService with the mapping channel and instance id' do
        expect(ServiceBot::AiAgent::Services::WhitelistCleanupService).to receive(:new).with(
          channel_type: 'SLACK', channel_instance_id: 'WS-XYZ'
        ).and_return(whitelist_cleanup_service)
        expect(whitelist_cleanup_service).to receive(:call)
        active_agent.send(:clear_mapping_whitelisting, slack_mapping)
      end
    end
  end

  describe 'private methods' do
    describe '#ensure_primary_language!' do
      it 'adds primary_language when not present' do
        agent[:additional_properties] = { 'other_key' => 'value' }
        agent.send(:ensure_primary_language!)

        expect(agent.additional_properties[:primary_language]).to eq('en')
        expect(agent.additional_properties[:other_key]).to eq('value')
      end

      it 'does not override existing primary_language' do
        agent[:additional_properties] = { 'primary_language' => 'fr' }
        agent.send(:ensure_primary_language!)

        expect(agent.additional_properties[:primary_language]).to eq('fr')
      end

      it 'handles nil additional_properties' do
        agent[:additional_properties] = nil
        agent.send(:ensure_primary_language!)

        expect(agent.additional_properties[:primary_language]).to eq('en')
      end
    end
  end
end

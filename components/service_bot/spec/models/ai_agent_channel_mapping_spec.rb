# frozen_string_literal: true

require 'spec_helper'
require Rails.root.join('components/service_bot/spec/helpers/ai_agent_factory')

RSpec.describe AiAgentChannelMapping, type: :model do
  def build_mapping(options = {})
    AiAgentChannelMapping.new({
      account_id: @account.id,
      ai_agent_id: 1,
      channel: :support_portal,
      channel_instance_id: '1'
    }.merge(options))
  end

  def create_mapping(options = {})
    mapping = build_mapping(options)
    mapping.save(validate: false)
    mapping
  end

  describe 'constants' do
    it 'defines DEPLOYMENT_STATUSES with correct values' do
      expect(AiAgentChannelMapping::DEPLOYMENT_STATUSES).to eq(
        not_configured: 'not_configured',
        deployed_with_testing: 'deployed_with_testing',
        deployed: 'deployed',
        undeployed_with_testing: 'undeployed_with_testing',
        undeployed: 'undeployed'
      )
    end

    it 'defines ADDITIONAL_SETTINGS_DEFAULTS with correct values' do
      expect(AiAgentChannelMapping::ADDITIONAL_SETTINGS_DEFAULTS).to eq(
        testing_mode: false,
        testing_group: {}
      )
    end

    it 'defines ACCOUNT_LEVEL_CHANNELS for bootstrap and account checks' do
      expect(AiAgentChannelMapping::ACCOUNT_LEVEL_CHANNELS).to eq(
        slack: 'SLACK',
        msteams: 'MS_TEAMS',
        support_portal: 'support_portal',
        gchat: 'GCHAT'
      )
      expect(AiAgentChannelMapping::ACCOUNT_LEVEL_CHANNELS.values).to all(be_in(described_class.channels.keys))
    end
  end

  describe 'associations' do
    it { is_expected.to belong_to(:account) }
    it { is_expected.to belong_to(:ai_agent).optional(true) }
  end

  describe 'validations' do
    it { is_expected.to validate_presence_of(:account_id) }
    it { is_expected.to validate_presence_of(:ai_agent_id) }
    it { is_expected.to validate_presence_of(:channel) }
    it { is_expected.to validate_presence_of(:channel_instance_id) }

    it 'validates uniqueness of channel_instance_id scoped to account_id, ai_agent_id, and channel' do
      create_mapping(channel_instance_id: '1', ai_agent_id: 1, channel: :support_portal)
      duplicate = build_mapping(channel_instance_id: '1', ai_agent_id: 1, channel: :support_portal)
      expect(duplicate).not_to be_valid
      expect(duplicate.errors[:channel_instance_id]).to be_present
    end

    it 'allows same channel_instance_id for different ai_agent_id' do
      create_mapping(channel_instance_id: '1', ai_agent_id: 1, channel: :support_portal)
      different_agent = build_mapping(channel_instance_id: '1', ai_agent_id: 2, channel: :support_portal)
      expect(different_agent).to be_valid
    end

    it 'allows same channel_instance_id for different channel' do
      create_mapping(channel_instance_id: '1', ai_agent_id: 1, channel: :support_portal)
      different_channel = build_mapping(channel_instance_id: '1', ai_agent_id: 1, channel: :SLACK)
      expect(different_channel).to be_valid
    end

    describe 'validate_single_active_agent_per_channel_instance' do
      it 'invalidates and logs when another agent is already active for the same channel instance' do
        create_mapping(ai_agent_id: 1, channel: :support_portal, channel_instance_id: '1', status: :active)
        other_agent = build_mapping(ai_agent_id: 2, channel: :support_portal, channel_instance_id: '1', status: :active)
        expect(Rails.logger).to receive(:warn).with(a_string_including('channel_instance_already_deployed'))
        aggregate_failures do
          expect(other_agent).not_to be_valid
          expect(other_agent.errors[:base]).to be_present
        end
      end

      it 'does not add an error or log when no other agent is active for the channel instance' do
        mapping = build_mapping(ai_agent_id: 1, channel: :support_portal, channel_instance_id: '1', status: :active)
        expect(Rails.logger).not_to receive(:warn)
        expect(mapping).to be_valid
      end

      it 'does not trigger validation when status is not active (activating? guard)' do
        create_mapping(ai_agent_id: 1, channel: :support_portal, channel_instance_id: '1', status: :active)
        draft_mapping = build_mapping(ai_agent_id: 2, channel: :support_portal, channel_instance_id: '1', status: :draft)
        expect(Rails.logger).not_to receive(:warn)
        expect(draft_mapping).to be_valid
      end

      it 'triggers validation on re-validation immediately after a status-activating save (saved_change_to_status?)' do
        create_mapping(ai_agent_id: 2, channel: :support_portal, channel_instance_id: '1', status: :active)
        mapping = build_mapping(ai_agent_id: 1, channel: :support_portal, channel_instance_id: '1', status: :active)
        mapping.save(validate: false)
        expect(Rails.logger).to receive(:warn).with(a_string_including('channel_instance_already_deployed'))
        aggregate_failures do
          expect(mapping.valid?).to be false
          expect(mapping.errors[:base]).to be_present
        end
      end

      it 'does not trigger validation when an active record is re-validated without a status change' do
        mapping = create_mapping(status: :active)
        mapping.reload
        expect(Rails.logger).not_to receive(:warn)
        mapping.valid?
      end

      it 'allows activating when another agent is active on a different channel instance' do
        create_mapping(ai_agent_id: 1, channel: :support_portal, channel_instance_id: '1', status: :active)
        other_instance = build_mapping(ai_agent_id: 2, channel: :support_portal, channel_instance_id: '2', status: :active)
        expect(other_instance).to be_valid
      end
    end
  end

  describe 'enum channel' do
    it { is_expected.to define_enum_for(:channel).with_values(SLACK: 1, MS_TEAMS: 2, support_portal: 3, GCHAT: 4).with_prefix(:channel) }

    it 'generates prefixed predicate methods' do
      mapping = build_mapping(channel: :support_portal)
      aggregate_failures do
        expect(mapping.channel_support_portal?).to be true
        expect(mapping.channel_SLACK?).to be false
        expect(mapping.channel_MS_TEAMS?).to be false
      end
    end
  end

  describe 'enum status' do
    it { is_expected.to define_enum_for(:status).with_values(draft: 0, active: 1, archived: 2) }

    it 'defaults to draft' do
      mapping = build_mapping
      expect(mapping.status).to eq('draft')
    end
  end

  describe 'db indexes' do
    it { is_expected.to have_db_index([:account_id, :ai_agent_id, :channel, :channel_instance_id]).unique(true) }
    it { is_expected.to have_db_index([:account_id, :channel]) }
    it { is_expected.to have_db_index([:account_id, :ai_agent_id]) }
  end

  describe 'scopes' do
    before(:each) do
      @active_mapping   = create_mapping(channel: :support_portal, channel_instance_id: '1', ai_agent_id: 10, status: :active)
      @draft_mapping    = create_mapping(channel: :SLACK,          channel_instance_id: '2', ai_agent_id: 10, status: :draft)
      @archived_mapping = create_mapping(channel: :MS_TEAMS,       channel_instance_id: '3', ai_agent_id: 20, status: :archived)
    end

    describe '.by_channel' do
      it 'returns only mappings for the given channel' do
        results = AiAgentChannelMapping.by_channel(:support_portal)
        expect(results).to include(@active_mapping)
        expect(results).not_to include(@draft_mapping, @archived_mapping)
      end
    end

    describe '.by_ai_agent' do
      it 'returns only mappings for the given ai_agent_id' do
        results = AiAgentChannelMapping.by_ai_agent(10)
        aggregate_failures do
          expect(results).to include(@active_mapping, @draft_mapping)
          expect(results).not_to include(@archived_mapping)
        end
      end
    end

    describe '.by_channel_instance' do
      it 'returns only mappings for the given channel_instance_id' do
        results = AiAgentChannelMapping.by_channel_instance('1')
        expect(results).to include(@active_mapping)
        expect(results).not_to include(@draft_mapping, @archived_mapping)
      end
    end

    describe '.active' do
      it 'returns only mappings with active status' do
        results = AiAgentChannelMapping.active
        aggregate_failures do
          expect(results).to include(@active_mapping)
          expect(results).not_to include(@draft_mapping, @archived_mapping)
        end
      end
    end

    describe '.inactive' do
      it 'returns only mappings with draft status' do
        results = AiAgentChannelMapping.inactive
        aggregate_failures do
          expect(results).to include(@draft_mapping)
          expect(results).not_to include(@active_mapping, @archived_mapping)
        end
      end
    end
  end

  describe '.active_mapping_exists_for_account_channel?' do
    before { @account.make_current }

    it 'returns true when the account has an active mapping for the channel with an active agent' do
      agent = create_ai_agent(status: :active)
      create_ai_agent_channel_mapping(
        ai_agent_id: agent.id,
        channel: :SLACK,
        channel_instance_id: 'ws-1',
        status: :active
      )
      expect(described_class.active_mapping_exists_for_account_channel?(@account.id, 'SLACK')).to be(true)
    end

    it 'returns false when there are only non-active mappings' do
      agent = create_ai_agent(status: :active)
      create_ai_agent_channel_mapping(
        ai_agent_id: agent.id,
        channel: :SLACK,
        channel_instance_id: 'ws-1',
        status: :draft
      )
      expect(described_class.active_mapping_exists_for_account_channel?(@account.id, 'SLACK')).to be(false)
    end

    it 'returns false when the linked agent is not active' do
      agent = create_ai_agent(status: :inactive)
      create_ai_agent_channel_mapping(
        ai_agent_id: agent.id,
        channel: :SLACK,
        channel_instance_id: 'ws-1',
        status: :active
      )
      expect(described_class.active_mapping_exists_for_account_channel?(@account.id, 'SLACK')).to be(false)
    end

    %i[GCHAT support_portal].each do |channel|
      it "returns true for active #{channel} mapping at account level" do
        agent = create_ai_agent(status: :active)
        create_ai_agent_channel_mapping(
          ai_agent_id: agent.id,
          channel: channel,
          channel_instance_id: 'instance-1',
          status: :active
        )
        channel_key = (channel == :support_portal) ? 'support_portal' : channel.to_s
        expect(described_class.active_mapping_exists_for_account_channel?(@account.id, channel_key)).to be(true)
      end
    end
  end

  describe '#additional_settings' do
    it 'returns an empty HashWithIndifferentAccess when column is nil' do
      mapping = create_mapping
      mapping.update_column(:additional_settings, nil)
      result = mapping.reload.additional_settings
      aggregate_failures do
        expect(result).to be_a(HashWithIndifferentAccess)
        expect(result).to be_empty
      end
    end

    it 'returns stored value as HashWithIndifferentAccess' do
      mapping = create_mapping
      mapping.update_column(:additional_settings, { testing_mode: true })
      result = mapping.reload.additional_settings
      aggregate_failures do
        expect(result).to be_a(HashWithIndifferentAccess)
        expect(result[:testing_mode]).to be true
      end
    end
  end

  describe '#update_additional_settings' do
    it 'deep merges new values into existing settings' do
      mapping = create_mapping
      mapping.update_column(:additional_settings, { testing_mode: true, deployed_by: 1 })
      mapping.reload.tap do |m|
        m.update_additional_settings(deployed_by: 99)
        m.save(validate: false)
      end
      result = mapping.reload.additional_settings
      aggregate_failures do
        expect(result[:testing_mode]).to be true
        expect(result[:deployed_by]).to eq(99)
      end
    end

    it 'treats nil values as empty hash without raising' do
      mapping = create_mapping
      expect { mapping.update_additional_settings(nil) }.not_to raise_error
    end
  end

  describe '#read_additional_setting' do
    it 'returns the stored value when present' do
      mapping = create_mapping
      mapping.update_column(:additional_settings, { testing_mode: true })
      expect(mapping.reload.read_additional_setting(:testing_mode)).to be true
    end

    it 'returns the ADDITIONAL_SETTINGS_DEFAULTS value when setting is nil' do
      mapping = create_mapping
      aggregate_failures do
        expect(mapping.read_additional_setting(:testing_mode)).to be false
        expect(mapping.read_additional_setting(:testing_group)).to eq({})
      end
    end

    it 'returns nil when key has no default and is not set' do
      mapping = create_mapping
      aggregate_failures do
        expect(mapping.read_additional_setting(:deployed_at)).to be_nil
        expect(mapping.read_additional_setting(:deployed_by)).to be_nil
      end
    end
  end

  describe '#testing_mode' do
    it 'returns false when not set' do
      mapping = create_mapping
      expect(mapping.testing_mode).to be false
    end

    it 'returns stored value when set' do
      mapping = create_mapping
      mapping.testing_mode = true
      expect(mapping.testing_mode).to be true
    end
  end

  describe '#testing_mode=' do
    it 'persists value through additional_settings' do
      mapping = create_mapping
      mapping.testing_mode = true
      mapping.save(validate: false)
      expect(mapping.reload.testing_mode).to be true
    end
  end

  describe '#testing_group' do
    it 'returns empty hash when not set' do
      mapping = create_mapping
      expect(mapping.testing_group).to eq({})
    end

    it 'returns stored value when set' do
      group_data = { 'users' => [101, 102], 'channel_id' => 'C987654321' }
      mapping = create_mapping
      mapping.testing_group = group_data
      expect(mapping.testing_group).to eq(group_data)
    end
  end

  describe '#testing_group=' do
    it 'persists value through additional_settings' do
      group_data = { 'users' => [101], 'channel_name' => 'ai-agent-pilot' }
      mapping = create_mapping
      mapping.testing_group = group_data
      mapping.save(validate: false)
      expect(mapping.reload.testing_group).to eq(group_data)
    end
  end

  describe '#deployed_at' do
    it 'returns nil when not set' do
      mapping = create_mapping
      expect(mapping.deployed_at).to be_nil
    end

    it 'returns stored value when set' do
      timestamp = '2026-01-19T10:00:00Z'
      mapping = create_mapping
      mapping.deployed_at = timestamp
      expect(mapping.deployed_at).to eq(timestamp)
    end
  end

  describe '#deployed_at=' do
    it 'persists value through additional_settings' do
      timestamp = '2026-01-19T10:00:00Z'
      mapping = create_mapping
      mapping.deployed_at = timestamp
      mapping.save(validate: false)
      expect(mapping.reload.deployed_at).to eq(timestamp)
    end
  end

  describe '#deployed_by' do
    it 'returns nil when not set' do
      mapping = create_mapping
      expect(mapping.deployed_by).to be_nil
    end

    it 'returns stored value when set' do
      mapping = create_mapping
      mapping.deployed_by = 123
      expect(mapping.deployed_by).to eq(123)
    end
  end

  describe '#deployed_by=' do
    it 'persists value through additional_settings' do
      mapping = create_mapping
      mapping.deployed_by = 123
      mapping.save(validate: false)
      expect(mapping.reload.deployed_by).to eq(123)
    end
  end

  describe '#launched_channels' do
    it 'returns an empty array when column is nil' do
      mapping = create_mapping
      mapping.update_column(:launched_channels, nil)
      expect(mapping.reload.launched_channels).to eq([])
    end

    it 'returns each element as HashWithIndifferentAccess' do
      channel_data = [{ 'team_name' => 'Admin Team', 'priorities' => [], 'channel_name' => 'Test - Admin Genie', 'external_group_parent_id' => '1361' }]
      mapping = create_mapping
      mapping.update_column(:launched_channels, channel_data)
      result = mapping.reload.launched_channels
      aggregate_failures do
        expect(result).to be_an(Array)
        expect(result.first).to be_a(HashWithIndifferentAccess)
        expect(result.first[:team_name]).to eq('Admin Team')
        expect(result.first['channel_name']).to eq('Test - Admin Genie')
      end
    end

    it 'returns multiple channel entries' do
      channel_data = [
        { 'team_name' => 'Team A', 'priorities' => [1], 'channel_name' => 'Channel A', 'external_group_parent_id' => '100' },
        { 'team_name' => 'Team B', 'priorities' => [],  'channel_name' => 'Channel B', 'external_group_parent_id' => '200' }
      ]
      mapping = create_mapping
      mapping.update_column(:launched_channels, channel_data)
      expect(mapping.reload.launched_channels.size).to eq(2)
    end
  end

  describe '#launched_channels=' do
    it 'sets the launched_channels value' do
      channel_data = [{ 'team_name' => 'Admin Team', 'priorities' => [], 'channel_name' => 'Test - Admin Genie', 'external_group_parent_id' => '1361' }]
      mapping = create_mapping
      mapping.launched_channels = channel_data
      mapping.save(validate: false)
      result = mapping.reload.launched_channels
      aggregate_failures do
        expect(result).to be_an(Array)
        expect(result.first[:team_name]).to eq('Admin Team')
      end
    end

    it 'sets to empty array when nil is passed' do
      mapping = create_mapping
      mapping.launched_channels = nil
      mapping.save(validate: false)
      expect(mapping.reload.launched_channels).to eq([])
    end

    it 'replaces existing launched_channels with the new list (does not union)' do
      old_data = [{ 'team_name' => 'Old Team', 'priorities' => [], 'channel_name' => 'Old Channel', 'external_group_parent_id' => '999' }]
      new_data = [{ 'team_name' => 'New Team', 'priorities' => [], 'channel_name' => 'New Channel', 'external_group_parent_id' => '111' }]
      mapping = create_mapping
      mapping.update_column(:launched_channels, old_data)
      mapping.reload.tap do |m|
        m.launched_channels = new_data
        m.save(validate: false)
      end
      result = mapping.reload.launched_channels
      aggregate_failures do
        expect(result.size).to eq(1)
        expect(result.first[:team_name]).to eq('New Team')
      end
    end

    it 'allows de-selecting (removing) a previously launched channel' do
      a = { 'team_name' => 'A', 'priorities' => [], 'channel_name' => 'A', 'external_group_parent_id' => '1' }
      b = { 'team_name' => 'B', 'priorities' => [], 'channel_name' => 'B', 'external_group_parent_id' => '2' }
      mapping = create_mapping
      mapping.update_column(:launched_channels, [a, b])
      mapping.reload.tap do |m|
        m.launched_channels = [a]
        m.save(validate: false)
      end
      result = mapping.reload.launched_channels
      expect(result.size).to eq(1)
      expect(result.first[:team_name]).to eq('A')
    end

    it 'de-duplicates entries within the assigned list' do
      channel = { 'team_name' => 'Team A', 'priorities' => [], 'channel_name' => 'Channel A', 'external_group_parent_id' => '100' }
      mapping = create_mapping
      mapping.launched_channels = [channel, channel]
      mapping.save(validate: false)
      expect(mapping.reload.launched_channels.size).to eq(1)
    end
  end

  describe '#clear_agent_channel_mapping_from_cache (after_commit callback)' do
    it 'clears model-level cache on update' do
      mapping = create_mapping(status: :active)
      expect(AiAgentChannelMapping).to receive(:clear_active_agent_channel_instance_mapping_from_cache)
        .with(mapping.account_id, mapping.channel, mapping.channel_instance_id)
      mapping.update!(status: :draft)
    end

    it 'clears model-level cache on destroy' do
      mapping = create_mapping(status: :active)
      expect(AiAgentChannelMapping).to receive(:clear_active_agent_channel_instance_mapping_from_cache)
        .with(mapping.account_id, mapping.channel, mapping.channel_instance_id)
      mapping.destroy!
    end

    it 'does not clear cache on create' do
      expect(AiAgentChannelMapping).not_to receive(:clear_active_agent_channel_instance_mapping_from_cache)
      create_mapping(status: :draft)
    end
  end

  describe '#deployment_status' do
    context 'when record has not been saved (new_record?)' do
      it 'returns not_configured' do
        mapping = build_mapping
        expect(mapping.deployment_status).to eq('not_configured')
      end
    end

    context 'when status is draft and testing_mode is nil' do
      it 'returns undeployed' do
        mapping = create_mapping(status: :draft)
        mapping.update_column(:additional_settings, nil)
        expect(mapping.reload.deployment_status).to eq('undeployed')
      end
    end

    context 'when status is active' do
      it 'returns deployed_with_testing when testing_mode is true' do
        mapping = create_mapping(status: :active)
        mapping.testing_mode = true
        expect(mapping.deployment_status).to eq('deployed_with_testing')
      end

      it 'returns deployed when testing_mode is false' do
        mapping = create_mapping(status: :active)
        mapping.testing_mode = false
        expect(mapping.deployment_status).to eq('deployed')
      end
    end

    context 'when status is not active (draft/archived) and testing_mode is present' do
      it 'returns undeployed_with_testing when testing_mode is true' do
        mapping = create_mapping(status: :draft)
        mapping.testing_mode = true
        expect(mapping.deployment_status).to eq('undeployed_with_testing')
      end

      it 'returns undeployed when testing_mode is false' do
        mapping = create_mapping(status: :archived)
        mapping.testing_mode = false
        expect(mapping.deployment_status).to eq('undeployed')
      end
    end
  end

end

# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::AiAgent::Services::WhitelistEnsureService, type: :unit do
  let(:create_action) { instance_double(ServiceBot::Actions::CreateWhitelistGroups, call: true) }

  before do
    allow(ServiceBot::Actions::CreateWhitelistGroups).to receive(:new).and_return(create_action)
  end

  def build_mapping(channel:, instance_id:, launched: [], testing_group: nil)
    instance_double(
      AiAgentChannelMapping,
      channel: channel,
      channel_instance_id: instance_id,
      launched_channels: launched,
      testing_group: testing_group
    )
  end

  describe '#call' do
    context 'when mapping is nil' do
      it 'no-ops without raising' do
        expect { described_class.new(mapping: nil).call }.not_to raise_error
        expect(ServiceBot::Actions::CreateWhitelistGroups).not_to have_received(:new)
      end
    end

    context 'with a Slack mapping that has launched_channels' do
      let(:mapping) do
        build_mapping(
          channel: 'SLACK',
          instance_id: 'WS-1',
          launched: [{ id: 'gid-1', channel_name: 'general' }, { id: 'gid-2', channel_name: 'random' }]
        )
      end

      it 'creates the whitelist with the slack realm and ids from launched_channels' do
        described_class.new(mapping: mapping).call
        expect(ServiceBot::Actions::CreateWhitelistGroups).to have_received(:new).with(
          { group_ids: %w[gid-1 gid-2], realm: 'slack', workspace_id: 'WS-1' }
        )
        expect(create_action).to have_received(:call)
      end

      it 'logs an info message with the channel and count' do
        allow(Rails.logger).to receive(:info)
        described_class.new(mapping: mapping).call
        expect(Rails.logger).to have_received(:info).with(/ensured whitelisting channel=SLACK.*count=2/)
      end
    end

    context 'with an MS Teams mapping' do
      let(:mapping) do
        build_mapping(
          channel: 'MS_TEAMS',
          instance_id: 'TENANT-9',
          launched: [{ 'id' => 'gid-3', 'channel_name' => 'general' }]
        )
      end

      it 'uses the ms_teams realm and tenant id' do
        described_class.new(mapping: mapping).call
        expect(ServiceBot::Actions::CreateWhitelistGroups).to have_received(:new).with(
          { group_ids: ['gid-3'], realm: 'ms_teams', workspace_id: 'TENANT-9' }
        )
      end
    end

    context 'when a channel entry is not a Hash' do
      let(:mapping) do
        build_mapping(
          channel: 'SLACK',
          instance_id: 'WS-1',
          launched: ['not-a-hash', { id: 'gid-ok' }]
        )
      end

      it 'skips non-hash channels and still whitelists valid ids' do
        described_class.new(mapping: mapping).call
        expect(ServiceBot::Actions::CreateWhitelistGroups).to have_received(:new).with(
          hash_including(group_ids: ['gid-ok'])
        )
      end
    end

    context 'when launched_channels and testing_group.channels overlap' do
      let(:mapping) do
        build_mapping(
          channel: 'SLACK',
          instance_id: 'WS-1',
          launched: [{ id: 'gid-1' }, { id: 'gid-2' }],
          testing_group: { 'channels' => [{ 'id' => 'gid-2' }, { 'id' => 'gid-3' }] }
        )
      end

      it 'unions launched and testing channels and deduplicates' do
        described_class.new(mapping: mapping).call
        expect(ServiceBot::Actions::CreateWhitelistGroups).to have_received(:new).with(
          hash_including(group_ids: %w[gid-1 gid-2 gid-3])
        )
      end
    end

    context 'when only testing_group.channels are present' do
      let(:mapping) do
        build_mapping(
          channel: 'SLACK',
          instance_id: 'WS-1',
          launched: [],
          testing_group: { channels: [{ id: 'gid-9' }] }
        )
      end

      it 'whitelists testing channels' do
        described_class.new(mapping: mapping).call
        expect(ServiceBot::Actions::CreateWhitelistGroups).to have_received(:new).with(
          hash_including(group_ids: ['gid-9'])
        )
      end
    end

    context 'when channel hashes are missing the freshconnect id' do
      let(:mapping) do
        build_mapping(
          channel: 'SLACK',
          instance_id: 'WS-1',
          launched: [{ id: 'gid-1' }, { channel_name: 'no-id' }, { id: nil }, { id: '' }]
        )
      end

      it 'skips entries without a present id' do
        described_class.new(mapping: mapping).call
        expect(ServiceBot::Actions::CreateWhitelistGroups).to have_received(:new).with(
          hash_including(group_ids: ['gid-1'])
        )
      end
    end

    context 'when there are no channels to whitelist' do
      let(:mapping) { build_mapping(channel: 'SLACK', instance_id: 'WS-1') }

      it 'does not call freshconnect' do
        described_class.new(mapping: mapping).call
        expect(ServiceBot::Actions::CreateWhitelistGroups).not_to have_received(:new)
      end
    end

    context 'with an unsupported channel type (e.g. support_portal)' do
      let(:mapping) do
        build_mapping(channel: 'support_portal', instance_id: 'P1', launched: [{ id: 'gid-1' }])
      end

      it 'no-ops without calling freshconnect' do
        described_class.new(mapping: mapping).call
        expect(ServiceBot::Actions::CreateWhitelistGroups).not_to have_received(:new)
      end
    end

    context 'with a blank channel_instance_id' do
      let(:mapping) { build_mapping(channel: 'SLACK', instance_id: '', launched: [{ id: 'gid-1' }]) }

      it 'no-ops' do
        described_class.new(mapping: mapping).call
        expect(ServiceBot::Actions::CreateWhitelistGroups).not_to have_received(:new)
      end
    end

    context 'when CreateWhitelistGroups raises' do
      let(:mapping) do
        build_mapping(channel: 'SLACK', instance_id: 'WS-1', launched: [{ id: 'gid-1' }])
      end

      before do
        allow(create_action).to receive(:call).and_raise(StandardError.new('boom'))
        allow(Rails.logger).to receive(:error)
      end

      it 'logs and swallows the error so deploy can still succeed' do
        expect do
          described_class.new(mapping: mapping).call
        end.not_to raise_error
        expect(Rails.logger).to have_received(:error).with(/failed channel=SLACK.*boom/)
      end
    end
  end

  describe '#channel_ids_from' do
    let(:mapping) { build_mapping(channel: 'SLACK', instance_id: 'WS-1') }
    let(:service) { described_class.new(mapping: mapping) }

    it 'extracts ids from both string-key and symbol-key hash channels' do
      channels = [{ 'id' => 'gid-1' }, { id: 'gid-2' }, { channel_name: 'missing-id' }]

      result = service.send(:channel_ids_from, channels)
      expect(result).to eq(%w[gid-1 gid-2])
    end

    it 'ignores non-Hash channel entries safely' do
      channels = [{ 'id' => 'gid-1' }, double('ChannelObject')]

      result = service.send(:channel_ids_from, channels)
      expect(result).to eq(['gid-1'])
    end
  end
end

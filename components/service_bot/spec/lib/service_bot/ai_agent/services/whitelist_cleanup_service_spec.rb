# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::AiAgent::Services::WhitelistCleanupService, type: :unit do
  let(:whitelisted_groups_action) { instance_double(ServiceBot::Actions::WhitelistedGroups) }
  let(:delete_action) { instance_double(ServiceBot::Actions::DeleteWhitelistGroups) }

  before do
    allow(ServiceBot::Actions::WhitelistedGroups).to receive(:new).and_return(whitelisted_groups_action)
    allow(ServiceBot::Actions::DeleteWhitelistGroups).to receive(:new).and_return(delete_action)
    allow(whitelisted_groups_action).to receive(:group_ids).and_return([])
    allow(delete_action).to receive(:call)
  end

  describe '#call' do
    context 'with a Slack channel mapping that has whitelisted groups' do
      before do
        allow(whitelisted_groups_action).to receive(:group_ids).and_return(%w[gid-1 gid-2])
      end

      it 'fetches whitelisted groups using the lowercase realm and instance id' do
        described_class.new(channel_type: 'SLACK', channel_instance_id: 'WS-1').call
        expect(ServiceBot::Actions::WhitelistedGroups).to have_received(:new).with(
          { channel_type: 'slack', workspace_id: 'WS-1' }
        )
      end

      it 'calls DeleteWhitelistGroups with the fetched ids' do
        described_class.new(channel_type: 'SLACK', channel_instance_id: 'WS-1').call
        expect(ServiceBot::Actions::DeleteWhitelistGroups).to have_received(:new).with(
          { group_ids: %w[gid-1 gid-2], realm: 'slack', workspace_id: 'WS-1' }
        )
        expect(delete_action).to have_received(:call)
      end

      it 'logs an info message with the channel and count' do
        allow(Rails.logger).to receive(:info)
        described_class.new(channel_type: 'SLACK', channel_instance_id: 'WS-1').call
        expect(Rails.logger).to have_received(:info).with(/cleared whitelisting channel=SLACK.*count=2/)
      end
    end

    context 'with an MS Teams channel mapping' do
      before do
        allow(whitelisted_groups_action).to receive(:group_ids).and_return(['gid-3'])
      end

      it 'uses the ms_teams realm and tenant id' do
        described_class.new(channel_type: 'MS_TEAMS', channel_instance_id: 'TENANT-9').call
        expect(ServiceBot::Actions::WhitelistedGroups).to have_received(:new).with(
          { channel_type: 'ms_teams', workspace_id: 'TENANT-9' }
        )
        expect(ServiceBot::Actions::DeleteWhitelistGroups).to have_received(:new).with(
          { group_ids: ['gid-3'], realm: 'ms_teams', workspace_id: 'TENANT-9' }
        )
      end
    end

    context 'when there are no whitelisted groups' do
      it 'does not call DeleteWhitelistGroups' do
        described_class.new(channel_type: 'SLACK', channel_instance_id: 'WS-1').call
        expect(ServiceBot::Actions::DeleteWhitelistGroups).not_to have_received(:new)
      end
    end

    context 'when fetched ids contain nils' do
      before do
        allow(whitelisted_groups_action).to receive(:group_ids).and_return(['gid-1', nil, 'gid-2', nil])
      end

      it 'compacts nil ids before delete' do
        described_class.new(channel_type: 'SLACK', channel_instance_id: 'WS-1').call
        expect(ServiceBot::Actions::DeleteWhitelistGroups).to have_received(:new).with(
          hash_including(group_ids: %w[gid-1 gid-2])
        )
      end
    end

    context 'with an unsupported channel type (e.g. support_portal)' do
      it 'no-ops without calling freshconnect' do
        described_class.new(channel_type: 'support_portal', channel_instance_id: 'P1').call
        expect(ServiceBot::Actions::WhitelistedGroups).not_to have_received(:new)
        expect(ServiceBot::Actions::DeleteWhitelistGroups).not_to have_received(:new)
      end
    end

    context 'with a blank channel_instance_id' do
      it 'no-ops without calling freshconnect' do
        described_class.new(channel_type: 'SLACK', channel_instance_id: '').call
        expect(ServiceBot::Actions::WhitelistedGroups).not_to have_received(:new)
      end

      it 'no-ops on nil instance id' do
        described_class.new(channel_type: 'SLACK', channel_instance_id: nil).call
        expect(ServiceBot::Actions::WhitelistedGroups).not_to have_received(:new)
      end
    end

    context 'when fetching whitelisted groups raises' do
      before do
        allow(whitelisted_groups_action).to receive(:group_ids).and_raise(StandardError.new('upstream timeout'))
        allow(Rails.logger).to receive(:error)
      end

      it 'logs and swallows the error' do
        expect do
          described_class.new(channel_type: 'SLACK', channel_instance_id: 'WS-1').call
        end.not_to raise_error
        expect(Rails.logger).to have_received(:error).with(/failed channel=SLACK.*upstream timeout/)
      end
    end

    context 'when delete raises' do
      before do
        allow(whitelisted_groups_action).to receive(:group_ids).and_return(['gid-1'])
        allow(delete_action).to receive(:call).and_raise(StandardError.new('boom'))
        allow(Rails.logger).to receive(:error)
      end

      it 'logs and swallows the error' do
        expect do
          described_class.new(channel_type: 'SLACK', channel_instance_id: 'WS-1').call
        end.not_to raise_error
        expect(Rails.logger).to have_received(:error).with(/failed channel=SLACK.*boom/)
      end
    end
  end
end

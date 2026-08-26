# frozen_string_literal: true
require 'spec_helper'

RSpec.describe ServiceBot::Slack::CreateWhitelistGroupsService do
  context 'when multiturn_support_in_slack_channel? flag is enabled' do
    context 'when new whitelisted channels are added' do
      it 'calls create whitelist channels api' do
        allow_any_instance_of(Account).to receive(:multiturn_support_in_slack_channel?).and_return(true)
        allow(ServiceBot::Actions::CreateWhitelistGroups).to receive(:new).and_return(double(call: double(success?: true)))
        described_class.new(params: { slack: { existing_whitelist_groups: %w[1234 2345], new_whitelist_groups: ['45678'] } }).call
        expect(ServiceBot::Actions::CreateWhitelistGroups).to have_received(:new).with({ group_ids: %w[45678], realm: 'slack', workspace_id: nil})
      end
    end

    context 'when existing and new whitelisted channels are different' do
      it 'calls create whitelist channels api' do
        allow_any_instance_of(Account).to receive(:multiturn_support_in_slack_channel?).and_return(true)
        allow(ServiceBot::Actions::CreateWhitelistGroups).to receive(:new).and_return(double(call: double(success?: true)))
        described_class.new(params: { slack: { existing_whitelist_groups: ['1234'], new_whitelist_groups: ['4567'] } }).call
        expect(ServiceBot::Actions::CreateWhitelistGroups).to have_received(:new).with({ group_ids: ['4567'], realm: 'slack', workspace_id: nil})
      end
    end

    context 'when existing and new whitelisted channels are same' do
      it 'skips create whitelist channels api call' do
        allow_any_instance_of(Account).to receive(:multiturn_support_in_slack_channel?).and_return(true)
        allow(ServiceBot::Actions::WhitelistedGroups).to receive(:new).and_return(double(group_ids: ['1234']))
        allow(ServiceBot::Actions::CreateWhitelistGroups).to receive(:new).and_return(double(call: double(success?: true)))
        described_class.new(params: { slack: { existing_whitelist_groups: ['1234'], new_whitelist_groups: ['1234'] } }).call
        expect(ServiceBot::Actions::CreateWhitelistGroups).not_to have_received(:new)
      end
    end

    context 'when existing and new whitelisted channels are empty' do
      it 'skips create whitelist channels' do
        allow_any_instance_of(Account).to receive(:multiturn_support_in_slack_channel?).and_return(true)
        allow(ServiceBot::Actions::CreateWhitelistGroups).to receive(:new).and_return(double(call: double(success?: true)))
        described_class.new(params: { slack: { existing_whitelist_groups: '', new_whitelist_groups: [] } }).call
        expect(ServiceBot::Actions::CreateWhitelistGroups).not_to have_received(:new)
      end
    end

    context 'when existing whitelist channels is nil' do
      it 'calls create whitelist channels api' do
        allow_any_instance_of(Account).to receive(:multiturn_support_in_slack_channel?).and_return(true)
        allow(ServiceBot::Actions::CreateWhitelistGroups).to receive(:new).and_return(double(call: double(success?: true)))
        described_class.new(params: { slack: { existing_whitelist_groups: nil, new_whitelist_groups: ['1234'] } }).call
        expect(ServiceBot::Actions::CreateWhitelistGroups).to have_received(:new).with({ group_ids: ['1234'], realm: 'slack', workspace_id: nil})
      end
    end

    context 'when existing whitelist channels is empty' do
      it 'calls create whitelist channels api' do
        allow_any_instance_of(Account).to receive(:multiturn_support_in_slack_channel?).and_return(true)
        allow(ServiceBot::Actions::CreateWhitelistGroups).to receive(:new).and_return(double(call: double(success?: true)))
        described_class.new(params: { slack: { existing_whitelist_groups: '', new_whitelist_groups: ['1234'] } }).call
        expect(ServiceBot::Actions::CreateWhitelistGroups).to have_received(:new).with({ group_ids: ['1234'], realm: 'slack', workspace_id: nil})
      end
    end

    context 'when multiturn_support_in_slack_channel? flag is disabled' do
      it 'skips create whitelist channels' do
        allow_any_instance_of(Account).to receive(:multiturn_support_in_slack_channel?).and_return(false)
        allow(ServiceBot::Actions::WhitelistedGroups).to receive(:new).and_return(double(group_ids: ['1234']))
        allow(ServiceBot::Actions::CreateWhitelistGroups).to receive(:new).and_return(double(call: double(success?: true)))
        described_class.new(params: { slack: { existing_whitelist_groups: ['1234'], new_whitelist_groups: ['1234'] } }).call
        expect(ServiceBot::Actions::CreateWhitelistGroups).not_to have_received(:new)
      end
    end
  end
end

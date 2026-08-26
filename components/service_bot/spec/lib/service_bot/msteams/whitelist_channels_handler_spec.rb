# frozen_string_literal: true
require 'spec_helper'
require 'rails_helper'

RSpec.describe ServiceBot::Msteams::WhitelistChannelsHandler do
  describe '#call' do
    context 'when existing whitelist groups present' do
      it 'calls delete whitelist groups with groups to remove' do
        allow(ServiceBot::Actions::DeleteWhitelistGroups).to receive(:new).and_return(double(call: true))
        params = {'configs': {'existing_whitelist_groups': ['1234'], 'new_whitelist_groups': []} }
        ServiceBot::Msteams::WhitelistChannelsHandler.new(params: params).call
        expect(ServiceBot::Actions::DeleteWhitelistGroups).to have_received(:new).with({group_ids: ['1234'], realm: 'ms_teams'})
      end
    end
    context 'when new whitelist groups are added' do
      it 'calls create whitelist groups with groups to add' do
        allow(ServiceBot::Actions::CreateWhitelistGroups).to receive(:new).and_return(double(call: true))
        params = {'configs': {'existing_whitelist_groups': [], 'new_whitelist_groups': ['1234']} }
        ServiceBot::Msteams::WhitelistChannelsHandler.new(params: params).call
        expect(ServiceBot::Actions::CreateWhitelistGroups).to have_received(:new).with({group_ids: ['1234'], realm: 'ms_teams'})
      end
    end
    context 'when existing and new whitelisted groups are emtpy' do
      it 'skips create and delete whitelisted groups' do
        allow(ServiceBot::Actions::CreateWhitelistGroups).to receive(:new).and_return(double(call: true))
        allow(ServiceBot::Actions::DeleteWhitelistGroups).to receive(:new).and_return(double(call: true))
        params = {'configs': {'existing_whitelist_groups': [], 'new_whitelist_groups': []} }
        ServiceBot::Msteams::WhitelistChannelsHandler.new(params: params).call
        expect(ServiceBot::Actions::CreateWhitelistGroups).not_to have_received(:new)
        expect(ServiceBot::Actions::DeleteWhitelistGroups).not_to have_received(:new)
      end
    end
    context 'when existing and new whitelisted groups are same' do
      it 'skips create or delete whitelist groups' do
        allow(ServiceBot::Actions::CreateWhitelistGroups).to receive(:new).and_return(double(call: true))
        allow(ServiceBot::Actions::DeleteWhitelistGroups).to receive(:new).and_return(double(call: true))
        params = {'configs': {'existing_whitelist_groups': ['1234'], 'new_whitelist_groups': ['1234']} }
        ServiceBot::Msteams::WhitelistChannelsHandler.new(params: params).call
        expect(ServiceBot::Actions::CreateWhitelistGroups).not_to have_received(:new)
        expect(ServiceBot::Actions::DeleteWhitelistGroups).not_to have_received(:new)
      end
    end
  end
end

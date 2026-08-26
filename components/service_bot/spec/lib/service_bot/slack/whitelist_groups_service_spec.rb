# frozen_string_literal: true
require 'spec_helper'

RSpec.describe ServiceBot::Slack::WhitelistGroupsService do
  describe 'when groups whitelisting service is called' do
    context 'when given a list of bot added group ids' do
      it 'calls delete existing whitelist groups api and create new whitelist groups api' do
        allow(ServiceBot::Slack::DeleteWhitelistGroupsService).to receive(:new).and_return(double(call: true, success?: true))
        allow(ServiceBot::Slack::CreateWhitelistGroupsService).to receive(:new).and_return(double(call: true, success?: true))
        described_class.new(params: {"configs": { "whitelisted_groups": [{"id": "7839866231326801394"}, {"id": "7839866231326801720"}]}, "workspace_id": "ABCD12345"}).call
        expect(ServiceBot::Slack::DeleteWhitelistGroupsService).to have_received(:new).with(params: { group_ids: %w[7839866231326801394 7839866231326801720], "workspace_id": 'ABCD12345'})
        expect(ServiceBot::Slack::CreateWhitelistGroupsService).to have_received(:new).with(params: { group_ids: %w[7839866231326801394 7839866231326801720], "workspace_id": 'ABCD12345'})
      end
    end

    context 'when given a list of channel ids to which the bot has to be added' do
      it 'calls add bot to channels api and then delete and create whitelist groups api' do
        allow(ServiceBot::Slack::Collaboration::AddBotToChannel).to receive(:new).and_return(double(id: true, success?: true))
        allow(ServiceBot::Slack::DeleteWhitelistGroupsService).to receive(:new).and_return(double(call: true, success?: true))
        allow(ServiceBot::Slack::CreateWhitelistGroupsService).to receive(:new).and_return(double(call: true, success?: true))
        described_class.new(params: {"configs": { "whitelisted_groups": [{"id": "7839866231326801394"}, {"id": "7839866231326801720"},
                                    { "channel_id": "C07FQL6HS5U" }, { "channel_id": "C07FQLPNM0E" }]}, "workspace_id": nil}).call
        expect(ServiceBot::Slack::Collaboration::AddBotToChannel).to have_received(:new).exactly(2).times
        expect(ServiceBot::Slack::DeleteWhitelistGroupsService).to have_received(:new)
        expect(ServiceBot::Slack::CreateWhitelistGroupsService).to have_received(:new)
      end
    end
  end
end

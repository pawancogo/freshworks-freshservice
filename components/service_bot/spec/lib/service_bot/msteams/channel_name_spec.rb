# frozen_string_literal: true
require 'spec_helper'
RSpec.describe ServiceBot::Msteams::ChannelName do
  before_all do
    @account.main_portal_from_cache.make_current
  end

  def msteams_channel_name_response
    {
      'api_version': '1.0',
      'data': {
        'items': [
          {
            'id': '7839866231326734264',
            'realm_channel_id': '19:56709b3cf84b476c832c5f6cd0d9e111@thread.tacv2',
            'realm_channel_name': 'Design',
            'type': 'PUBLIC',
            'is_bot_present': true,
            'is_whitelisted': false
          }.with_indifferent_access
        ]
      }
    }
  end

  def stub_freshconnect_api_call
    allow(VirtualAgent::FreshconnectProxy).to receive(:call).and_return(Faraday::Response.new(status: 200, body: {}))
  end

  describe '#channel_name' do
    context 'when API returns channel name' do
      it 'return team name' do
        @agent.make_current
        stub_freshconnect_api_call
        allow(ServiceBot::Actions::MsteamsGroups).to receive(:new).with({ act_as: 'bot', group_parent_id: 1234 }).and_return(double('MsteamsGroups', call: Faraday::Response.new(body: msteams_channel_name_response)))
        expect(ServiceBot::Msteams::ChannelName.new(params: { group_parent_id: 1234, team_channel_id: 7839866231326734264 }).call).to eq('Design')
      end
    end

    context 'when API does not return team name' do
      it 'return nil' do
        @agent.make_current
        stub_freshconnect_api_call
        allow(ServiceBot::Actions::MsteamsGroups).to receive(:new).with({ act_as: 'bot', group_parent_id: 1234 }).and_return(double('MsteamsGroups', call: Faraday::Response.new(body: {})))
        expect(ServiceBot::Msteams::ChannelName.new(params: { group_parent_id: 1234, team_channel_id: 7839866231326734264 }).call).to eq(nil)
      end
    end

    context 'when group parent id is not valid' do
      it 'return nil' do
        @agent.make_current
        stub_freshconnect_api_call
        allow(ServiceBot::Actions::MsteamsGroups).to receive(:new).with({ act_as: 'bot', group_parent_id: 12341 }).and_return(double('MsteamsGroups', call: Faraday::Response.new(body: msteams_channel_name_response)))
        expect(ServiceBot::Msteams::ChannelName.new(params: { group_parent_id: 12341, team_channel_id: 783986623132116734264 }).call).to eq(nil)
      end
    end

    context 'when API throws error' do
      it 'return error message' do
        begin
          @agent.make_current
          stub_freshconnect_api_call
          allow(ServiceBot::Actions::MsteamsGroups).to receive(:new).with({ act_as: 'bot', group_parent_id: 12341 }).and_raise(StandardError)
          ServiceBot::Msteams::ChannelName.new(params: { group_parent_id: 12341, team_channel_id: 783986623132116734264 }).call
        end
      end
    end
  end
end

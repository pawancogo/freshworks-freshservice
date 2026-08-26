# frozen_string_literal: true
require 'spec_helper'
RSpec.describe ServiceBot::Msteams::TeamName do
  before_all do
    @account.main_portal_from_cache.make_current
  end

  def team_names_channel_response
    {
      'api_version': '1.0',
      'data': {
        'items': [
          {
            'group_parent_id': '6129',
            'external_id': '07a6c509-969e-45cf-85c1-c0e8e1fdf698',
            'name': 'U.S. Sales',
            'realm_team_id': '07a6c509-969e-45cf-85c1-c0e8e1fdf698',
            'realm_team_name': 'U.S. Sales',
            'is_bot_present': true,
            'is_archived': false
          }.with_indifferent_access
        ]
      }
    }
  end

  def stub_freshconnect_api_call
    allow(VirtualAgent::FreshconnectProxy).to receive(:call).and_return(Faraday::Response.new(status: 200, body: {}))
  end

  describe '#team_name' do
    context 'when API returns team name' do
      it 'return team name' do
        @agent.make_current
        stub_freshconnect_api_call
        allow(ServiceBot::Actions::GroupParents).to receive(:new).with({ act_as: 'bot' }).and_return(double('GroupParents', call: Faraday::Response.new(body: team_names_channel_response)))
        expect(ServiceBot::Msteams::TeamName.new(params: { group_parent_id: 6129 }).call).to eq('U.S. Sales')
      end
    end

    context 'when API does not return team name' do
      it 'return nil' do
        @agent.make_current
        stub_freshconnect_api_call
        allow(ServiceBot::Actions::GroupParents).to receive(:new).with({ act_as: 'bot' }).and_return(double('GroupParents', call: Faraday::Response.new(body: {})))
        expect(ServiceBot::Msteams::TeamName.new(params: { group_parent_id: 6129 }).call).to eq(nil)
      end
    end

    context 'when group parent id is not valid' do
      it 'return nil' do
        @agent.make_current
        stub_freshconnect_api_call
        allow(ServiceBot::Actions::GroupParents).to receive(:new).with({ act_as: 'bot' }).and_return(double('GroupParents', call: Faraday::Response.new(body: team_names_channel_response)))
        expect(ServiceBot::Msteams::TeamName.new(params: { group_parent_id: 6129123 }).call).to eq(nil)
      end
    end

    context 'when API throws error' do
      it 'return error message' do
        begin
          @agent.make_current
          stub_freshconnect_api_call
          allow(ServiceBot::Actions::GroupParents).to receive(:new).with({ act_as: 'bot' }).and_raise(StandardError)
          ServiceBot::Msteams::TeamName.new(params: { group_parent_id: 12341 }).call
        end
      end
    end
  end
end

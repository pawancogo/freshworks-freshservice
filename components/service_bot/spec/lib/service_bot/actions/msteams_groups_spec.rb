# frozen_string_literal: true

require 'spec_helper'
RSpec.describe ServiceBot::Actions::MsteamsGroups do
  setup :activate_authlogic

  MSTEAMS_GROUPS_PARAMS_ACT_AS_USER = { tool: 'ms_teams', group_parent_id: '2543' }.with_indifferent_access
  MSTEAMS_GROUPS_PARAMS_ACT_AS_BOT = { tool: 'ms_teams', group_parent_id: '2543', act_as: 'bot' }.with_indifferent_access
  MSTEAMS_GROUPS_RESPONSE_BODY = (JSON.parse '{"api_version": "1.0","data": {"next_cursor": null,"items": [{"id": "7839866231326676439","realm_channel_id": "19:134158578fef49aa877905bbf2852956@thread.tacv2","realm_channel_name": "test_19_04_03","type": "PUBLIC"},{"id": "7839866231326676450","realm_channel_id": "19:dd2b16fc78114f5a9bae5e5dea5f46cb@thread.tacv2","realm_channel_name": "my channel 19apr","type": "PUBLIC"}]}}').with_indifferent_access

  describe '#msteams_group' do
    context 'when act as user' do
      it 'calls the get groups api on channels' do
        @agent.make_current
        query_url = "#{SERVICE_BOT_CONFIG[:freshconnect][:host]}/api/collab/v1/group-parents/-/groups"
        stub_request(:get, query_url).with(query: { realm: 'ms_teams', act_as: 'user', group_parent_id: '2543', type: 'PUBLIC' }).to_return(body: MSTEAMS_GROUPS_RESPONSE_BODY.to_json, status: 200, headers: { content_type: 'application/json' })
        response = ServiceBot::Actions::MsteamsGroups.new(MSTEAMS_GROUPS_PARAMS_ACT_AS_USER).call
        expect(response.status).to eq(200)
        expect(response.body).to eq(MSTEAMS_GROUPS_RESPONSE_BODY)
      end
    end
    context 'when act as bot' do
      it 'calls the get groups api on channels' do
        query_url = "#{SERVICE_BOT_CONFIG[:freshconnect][:host]}/api/collab/v1/group-parents/-/groups"
        stub_request(:get, query_url).with(query: { realm: 'ms_teams', act_as: 'bot', group_parent_id: '2543', type: 'PUBLIC' }).to_return(body: MSTEAMS_GROUPS_RESPONSE_BODY.to_json, status: 200, headers: { content_type: 'application/json' })
        response = ServiceBot::Actions::MsteamsGroups.new(MSTEAMS_GROUPS_PARAMS_ACT_AS_BOT).call
        expect(response.status).to eq(200)
        expect(response.body).to eq(MSTEAMS_GROUPS_RESPONSE_BODY)
      end

      it 'calls the get groups api on channels' do
        @agent.make_current
        allow_any_instance_of(User).to receive(:email).and_return(nil)
        query_url = "#{SERVICE_BOT_CONFIG[:freshconnect][:host]}/api/collab/v1/group-parents/-/groups"
        stub_request(:get, query_url).with(query: { realm: 'ms_teams', act_as: 'bot', group_parent_id: '2543', type: 'PUBLIC' }).to_return(body: MSTEAMS_GROUPS_RESPONSE_BODY.to_json, status: 200, headers: { content_type: 'application/json' })
        response = ServiceBot::Actions::MsteamsGroups.new(MSTEAMS_GROUPS_PARAMS_ACT_AS_BOT).call
        expect(response.status).to eq(200)
        expect(response.body).to eq(MSTEAMS_GROUPS_RESPONSE_BODY)
      end

      it 'fetches the get groups api on channels' do
        query_url = "#{SERVICE_BOT_CONFIG[:freshconnect][:host]}/api/collab/v1/group-parents/-/groups"
        stub_request(:get, query_url).with(query: { realm: 'ms_teams', act_as: 'bot', group_parent_id: '2543', type: 'PUBLIC' }).to_return(body: MSTEAMS_GROUPS_RESPONSE_BODY.to_json, status: 200, headers: { content_type: 'application/json' })
        result = ServiceBot::Actions::MsteamsGroups.new(MSTEAMS_GROUPS_PARAMS_ACT_AS_BOT).fetch
        expect(result).to eq(MSTEAMS_GROUPS_RESPONSE_BODY[:data][:items])
      end
    end
  end
end

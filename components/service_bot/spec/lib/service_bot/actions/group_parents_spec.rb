# frozen_string_literal: true

require 'spec_helper'
RSpec.describe ServiceBot::Actions::GroupParents do
  setup :activate_authlogic

  GROUP_PARENTS_PARAMS_ACT_AS_USER = { tool: 'ms_teams' }.with_indifferent_access
  GROUP_PARENTS_PARAMS_ACT_AS_BOT = { tool: 'ms_teams', act_as: 'bot' }.with_indifferent_access
  GROUP_PARENTS_RESPONSE_BODY = (JSON.parse '{"api_version":"1.0","data":{"items":[{"group_parent_id":"2511","external_id":"b0141914-a2d2-49ee-80fd-61597961c084","name":"IT Ops","realm_team_id":"b0141914-a2d2-49ee-80fd-61597961c084","realm_team_name":"IT Ops","is_bot_present":true,"is_archived":false},{"group_parent_id":"2512","external_id":"deb05dfd-56e4-4e08-8a4e-3ed89d156e7e","name":"General Updates","realm_team_id":"deb05dfd-56e4-4e08-8a4e-3ed89d156e7e","realm_team_name":"General Updates","is_bot_present":true,"is_archived":false},{"external_id":"e85a65f6-1972-4b48-92ea-67d6115c4265","name":"IT Ops - Chennai","realm_team_id":"e85a65f6-1972-4b48-92ea-67d6115c4265","realm_team_name":"IT Ops - Chennai","is_bot_present":false,"is_archived":false},{"external_id":"6c26064d-d0bd-47ed-a674-48c0f6315cc2","name":"Operations - Order Processing","realm_team_id":"6c26064d-d0bd-47ed-a674-48c0f6315cc2","realm_team_name":"Operations - Order Processing","is_bot_present":false,"is_archived":false},{"external_id":"040a49d4-cb40-484a-ad6e-4027660d83e7","name":"AnjiPublicTeam","realm_team_id":"040a49d4-cb40-484a-ad6e-4027660d83e7","realm_team_name":"AnjiPublicTeam","is_bot_present":false,"is_archived":false},{"external_id":"5a16e9a3-723c-427b-a624-6b57e5e11e8b","name":"Data Centre Support","realm_team_id":"5a16e9a3-723c-427b-a624-6b57e5e11e8b","realm_team_name":"Data Centre Support","is_bot_present":false,"is_archived":false}]}}').with_indifferent_access

  describe '#group_parent' do
    context 'when act as user' do
      it 'calls the get group parent api on channels' do
        @agent.make_current
        query_url = "#{SERVICE_BOT_CONFIG[:freshconnect][:host]}/api/collab/v1/group-parents?realm=ms_teams&act_as=user"
        stub_request(:get, query_url).to_return(body: GROUP_PARENTS_RESPONSE_BODY.to_json, status: 200, headers: { content_type: 'application/json' })
        response = ServiceBot::Actions::GroupParents.new(GROUP_PARENTS_PARAMS_ACT_AS_USER).call
        expect(response.status).to eq(200)
        expect(response.body).to eq(GROUP_PARENTS_RESPONSE_BODY)
      end
    end
    context 'when act as bot' do
      it 'calls the get group parent api on channels' do
        query_url = "#{SERVICE_BOT_CONFIG[:freshconnect][:host]}/api/collab/v1/group-parents?realm=ms_teams&act_as=bot"
        stub_request(:get, query_url).to_return(body: GROUP_PARENTS_RESPONSE_BODY.to_json, status: 200, headers: { content_type: 'application/json' })
        expect(ServiceBot::Actions::GroupParents.new(GROUP_PARENTS_PARAMS_ACT_AS_BOT).fetch).not_to be nil
      end

      it 'calls the get group parent api on channels' do
        @agent.make_current
        allow_any_instance_of(User).to receive(:email).and_return(nil)
        query_url = "#{SERVICE_BOT_CONFIG[:freshconnect][:host]}/api/collab/v1/group-parents?realm=ms_teams&act_as=bot"
        stub_request(:get, query_url).to_return(body: GROUP_PARENTS_RESPONSE_BODY.to_json, status: 200, headers: { content_type: 'application/json' })
        expect(ServiceBot::Actions::GroupParents.new(GROUP_PARENTS_PARAMS_ACT_AS_BOT).fetch).not_to be nil
      end
    end
  end
end

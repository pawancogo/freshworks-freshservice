# frozen_string_literal: true

require 'spec_helper'
RSpec.describe ServiceBot::Msteams::Collaboration::CreateGroup do
  setup :activate_authlogic

  before { @agent.make_current }
  before_all do
    @agent.make_current
  end

  CREATE_GROUP_MSTEAMS_PARAMS = { realm_channel_name: 'my channel', description: 'my description', realm_team_id: 2134, tool: ServiceBot::Collaboration::Constants::MS_TEAMS_TOOL }.with_indifferent_access

  BODY = { api_version: '1.0', data: { item: { id: '1' } } }.with_indifferent_access

  it 'calls the create group parent api on channels' do
    stub_request(:post, ServiceBot::Collaboration::Constants::CREATE_GROUP_URL).to_return(body: BODY.to_json, status: 202, headers: { content_type: 'application/json' })

    response = ServiceBot::Msteams::Collaboration::CreateGroup.new(CREATE_GROUP_MSTEAMS_PARAMS).call
    expect(response.status).to eq(202)
    expect(response.body).to eq(BODY)
  end
end

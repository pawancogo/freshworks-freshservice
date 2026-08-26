# frozen_string_literal: true

require 'spec_helper'
RSpec.describe ServiceBot::Msteams::Collaboration::AddBotToGroupParent do
  setup :activate_authlogic

  before { @agent.make_current }
  before_all do
    @agent.make_current
  end

  MSTEAMS_PARAMS = { parent_group_id: 2134, tool: 'ms_teams' }.with_indifferent_access

  it 'calls the add bot to group parent api on channels for msteams' do
    query_url = "#{SERVICE_BOT_CONFIG[:freshconnect][:host]}/api/collab/v1/group-parents"
    stub_request(:post, query_url).to_return(body: {}.to_json, status: 202, headers: { content_type: 'application/json' })

    response = ServiceBot::Msteams::Collaboration::AddBotToGroupParent.new(MSTEAMS_PARAMS).call
    expect(response.status).to eq(202)
    expect(response.body).to eq({})
  end
end

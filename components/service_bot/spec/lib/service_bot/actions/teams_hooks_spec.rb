# frozen_string_literal: true

require 'spec_helper'
RSpec.describe ServiceBot::Actions::TeamsHooks do
  def payload
    {
      "realm":"ms_teams",
      view_id: view_id,
      is_markdown: false,
      body: {
        delete_original: true
      }
    }
  end

  it 'calls the teams hooks api' do
    @agent.make_current
    stub_request(:put, "#{SERVICE_BOT_CONFIG[:freshconnect][:host]}/api/collab/v1/ext-messages/#{view_id}").to_return(body: {}.to_json, status: 200)
    expect(ServiceBot::Actions::TeamsHooks.new(payload: payload).call).to be_truthy
    expect(ServiceBot::Actions::TeamsHooks.new(payload: payload).call.body).to eq('{}')
  end

  def view_id
    '1663592770570'
  end
end

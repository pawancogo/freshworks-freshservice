# frozen_string_literal: true

require 'spec_helper'
RSpec.describe ServiceBot::Actions::SlackHooks do
  def payload
    {
      channel_id: 7839866231326566167,
      slack_response_url: 'https://hooks.slack.com/actions/T01E2HECPHA/2251241762612/QVOMrGhsiqLBLSxhNQjgfBPP',
      is_markdown: false,
      body: {
        delete_original: true
      }
    }
  end

  it 'calls the slack hooks api' do
    @agent.make_current
    # stub
    stub_request(:post, "#{SERVICE_BOT_CONFIG[:freshconnect][:host]}/api/collab/v1/messages/slack/hooks").to_return(body: {}.to_json, status: 200)
    # stub
    expect(ServiceBot::Actions::SlackHooks.new(payload: payload).call).to be_truthy
    expect(ServiceBot::Actions::SlackHooks.new(payload: payload).call.body).to eq('{}')
  end
end

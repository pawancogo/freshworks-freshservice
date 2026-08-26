# frozen_string_literal: true

require 'spec_helper'
RSpec.describe ServiceBot::Slack::ChannelLink do

  def link_params
    { "external_group_id" => "C02AMGWTWVC", "channel_id" => 7839866231326566085, "ts" => "1644300133.606279" }.with_indifferent_access
  end

  def params
    { "link_params" => link_params }.with_indifferent_access
  end

  def response
    { "STATUS" => "SUCCESS", "channel" => "C02AMGWTWVC", "ok" => true, "permalink" => "https://mylink.slack.com/archives/C02AMGWTWVC/p1644300133606279?thread_ts=1644300133.606279&cid=C02AMGWTWVC" }
  end

  it 'calls the slack channel permalink url. success case' do
    @agent.make_current
    # stub
    query_url = "#{SERVICE_BOT_CONFIG[:freshchannel][:host]}/api/v2/slack-proxy/channels/#{link_params[:channel_id]}/get-permalink?external_group_id=C02AMGWTWVC&ts=1644300133.606279"
    stub_request(:get, query_url).to_return(body: response.to_json, status: 200, headers: {"Content-Type" => "application/json"})
    expect(ServiceBot::Slack::ChannelLink.new(params: params).call).to be_truthy
  end

  it 'calls the slack channel permalink url. exception handling case' do
    @agent.make_current
    # stub
    allow_any_instance_of(ServiceBot::Actions::SlackPermalink).to receive(:http_call).and_return({ "STATUS" => "FAILURE", "channel" => "C02AMGWTWVC"})
    # stub
    ServiceBot::Slack::ChannelLink.new(params: params).call.should be_nil
  end
end

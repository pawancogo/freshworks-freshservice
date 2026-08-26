# frozen_string_literal: true

require 'spec_helper'
RSpec.describe ServiceBot::Slack::Collaboration::AddBotToChannel do
  setup :activate_authlogic

  before { @agent.make_current }
  before_all do
    @agent.make_current
  end

  SLACK_PARAMS = { parent_group_id: 7839866231326696897, tool: 'slack' }.with_indifferent_access

  it 'calls the add bot to group parent api on channels for slack' do
    query_url = "#{SERVICE_BOT_CONFIG[:freshconnect][:host]}/api/collab/v1/groups"
    stub_request(:post, query_url).to_return(body: {}.to_json, status: 202, headers: { content_type: 'application/json' })

    response = ServiceBot::Slack::Collaboration::AddBotToChannel.new(SLACK_PARAMS).call
    expect(response.body).to eql({})
    expect(response.status).to be(202)
  end

  describe '#id' do
    let(:service) { described_class.new(SLACK_PARAMS) }
    let(:response_body) { { 'data' => { 'item' => { 'id' => '12345' } } } }
    let(:query_url) { "#{SERVICE_BOT_CONFIG[:freshconnect][:host]}/api/collab/v1/groups" }
    before do
      @agent.make_current
    end

    context 'when response contains item id' do
      before do
        stub_request(:post, query_url)
          .to_return(
            body: response_body.to_json,
            status: 202,
            headers: { content_type: 'application/json' }
          )
      end
      it 'returns the item id from response' do
        expect(service.id).to eq('12345')
      end
    end

    context 'when response does not contain item id' do
      before do
        stub_request(:post, query_url)
          .to_return(
            body: {}.to_json,
            status: 202,
            headers: { content_type: 'application/json' }
          )
      end
      it 'returns nil' do
        expect(service.id).to be_nil
      end
    end

    context 'when response has different data structure' do
      let(:response_body) { { 'data' => { 'different_key' => { 'id' => '12345' } } } }
      before do
        stub_request(:post, query_url)
          .to_return(
            body: response_body.to_json,
            status: 202,
            headers: { content_type: 'application/json' }
          )
      end
      it 'returns nil' do
        expect(service.id).to be_nil
      end
    end
  end
end

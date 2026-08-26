# frozen_string_literal: true
require 'rspec'
RSpec.describe ServiceBot::Collaboration::SendThreadMessage do
  POST_THREAD_MESSAGE_PAYLOAD = {
    thread_parent_message: nil,
    thread: {
      context:true,
      id:1234
    },
    conversation:nil,
    message: {
      ext_body: {
        ms_teams: {
          type: 'ADAPTIVE_CARD',
          card_info: 'dummy_card'
        }
      },
      body: '-',
      post_as: 'BOT',
      opt: 'INTERNAL_AND_EXTERNAL',
      metadata: nil,
      source: 'freshservice',
      user_add: nil,
      type: '1'
    }
  }.with_indifferent_access

  POST_THREAD_MESSAGE_URL = "#{SERVICE_BOT_CONFIG[:freshconnect][:host]}/api/collab/v1/messages"

  POST_THREAD_MESSAGE_RESPONSE_PAYLOAD = {
    data: {
      items: [
        {
          id: '288069599123475168',
          conversation_id: 21234850,
          thread_id: 4012341461,
          created_at: '2024-01-13T16:22:58.366616Z'
        }
      ]
    },
    api_version: '1.0'
  }.with_indifferent_access

  before do
    @account.make_current
    @agent.make_current
    @params = { thread_id: 123, summary_text: 'this is a sample summary text', context: 'tickets', context_id: 123, tool: 'ms_teams' }
  end

  context 'when SendThreadMessage is called' do
    it 'should post the message to the existing ms teams thread' do
      allow_any_instance_of(Account).to receive(:tickets).and_return(@account.tickets)
      allow(@account.tickets).to receive(:find_by).and_return(@account.tickets.first)
      allow_any_instance_of(Helpdesk::Ticket).to receive(:collab).and_return(true)
      allow_any_instance_of(ServiceBot::Actions::MessagePayloadFactory).to receive(:collaboration_thread_message_payload).and_return(POST_THREAD_MESSAGE_PAYLOAD)
      stub_request(:post, POST_THREAD_MESSAGE_URL).to_return(body: POST_THREAD_MESSAGE_RESPONSE_PAYLOAD.to_json, status: 200, headers: { content_type: 'application/json' })
      response = ServiceBot::Collaboration::SendThreadMessage.new(@params).call
      expect(response.status).to eq(200)
      expect(response.body).to match_array(POST_THREAD_MESSAGE_RESPONSE_PAYLOAD)
    end
  end
end

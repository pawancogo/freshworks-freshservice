# frozen_string_literal: true
require 'spec_helper'
RSpec.describe ServiceBot::Collaboration::ConversationNoteHtml do
  setup :activate_authlogic
  include TicketHelper

  IMPORT_ENTIRE_CONVERSATION_PARAMS = { context: 'tickets', context_id: 909091, thread_id: 12345, tool: ServiceBot::Collaboration::Constants::MS_TEAMS_TOOL, next_cursor: nil }.with_indifferent_access
  FETCH_CONVERSATIONS_CHANNEL_RESPONSE_BODY_1 = {
    'api_version': '1.0',
    'data': {
      'items': [
        {
          'realm_message_id': '1695128729793',
          'body': '<FC_USER_NAME:John Diego> Looks like one of the *central router* is down. I had just reset the router. Router restart completed successfully. Confirming that there is no ~~outage~~ at

1. block B
2. block C
3. block D

> Dorothy followed her through many of the beautiful rooms in her [castle](http://www.dummy_page.com).',
          'sender': {
            'name': 'Thomas Fuller'
          },
          'edited': true,
          'attachments': [
            {
              'content_url': 'https://4p7vwv.sharepoint.com/sites/MSFT/Shared Documents/General/Reset_process.mov',
              'name': 'Reset_process.mov'
            }
          ],
          'created_at': '2023-09-19T11:07:29.791Z'
        }
      ],
      'next_cursor': 'hkjsdfknaskfbsdf'
    }
  }.with_indifferent_access

  FETCH_CONVERSATIONS_CHANNEL_RESPONSE_BODY_2 = {
    'api_version': '1.0',
    'data': {
      'items': [
        {
          'realm_message_id': '1695128729793',
          'body': '<FC_USER_NAME:John Diego> Looks like one of the *central router* is down. I had just reset the router. Router restart completed successfully. Confirming that there is no ~~outage~~ at

1. block B
2. block C
3. block D

> Dorothy followed her through many of the beautiful rooms in her [castle](http://www.dummy_page.com).',
          'sender': {
            'name': 'Thomas Fuller'
          },
          'edited': true,
          'attachments': [
            {
              'content_url': 'https://4p7vwv.sharepoint.com/sites/MSFT/Shared Documents/General/Reset_process.mov',
              'name': 'Reset_process.mov'
            }
          ],
          'created_at': '2023-09-19T11:07:29.791Z'
        },
        {
          'realm_message_id': '1695128729795',
          'body': '',
          'sender': {
            'name': 'John Doe'
          },
          'edited': true,
          'attachments': [
            {
              'content_url': 'https://4p7vwv.sharepoint.com/sites/MSFT/Shared Documents/General/Reset_process.mov',
              'name': 'Reset_process.mov'
            }
          ],
          'created_at': '2023-09-19T11:07:29.791Z'
        },
        {
          'realm_message_id': '1695128729795',
          'body': '',
          'type': 'adaptive_card',
          'sender': {
            'name': 'John Doe'
          },
          'edited': true,
          'attachments': [
            {
              'content_url': 'https://4p7vwv.sharepoint.com/sites/MSFT/Shared Documents/General/Reset_process.mov',
              'name': 'Reset_process.mov'
            }
          ],
          'created_at': '2023-09-19T11:07:29.791Z'
        }
      ],
      'next_cursor': ''
    }
  }.with_indifferent_access

  EMPTY_MSTEAMS_CONVERSATION = {
    'realm_message_id': '1695128729795',
    'body': '',
    'sender': {
      'name': 'John Doe'
    },
    'edited': true,
    'attachments': [],
    'created_at': '2023-09-19T11:07:29.791Z'
  }.with_indifferent_access

  FETCH_CONVERSATIONS_HTML_BODY = '<p><strong style="color: #12344D;">John Diego</strong> Looks like one of the <em>central router</em> is down. I had just reset the router. Router restart completed successfully. Confirming that there is no <del>outage</del> at</p><ol style="padding-left: 15px;"><li>block B</li><li>block C</li><li>block D</li></ol><blockquote><p>Dorothy followed her through many of the beautiful rooms in her <a href="http://www.dummy_page.com">castle</a>.</p></blockquote>'
  FETCH_CONVERSATIONS_HTML_ATTACHMENTS_BODY = '<a href="https://4p7vwv.sharepoint.com/sites/MSFT/Shared Documents/General/Reset_process.mov" target="_blank" rel="noopener noreferrer" style="vertical-align: middle; display: inline-block; max-width: 200px; overflow: hidden; text-overflow: ellipsis; white-space: nowrap;">            Reset_process.mov</a>'

  before_all do
    @agent.make_current
    @ticket = create_ticket({subject: 'Test ticket for collab', status: Ticket::TicketField::TicketStatus::OPEN})
  end

  after do
    @ticket.destroy
  end

  context 'when channel response is not correct' do
    it 'should return empty array if status is not 200' do
      allow_any_instance_of(ServiceBot::Collaboration::FetchConversations).to receive(:call).and_return(Faraday::Response.new(status: 400, body: {'message': 'Something went wrong'}))
      response = ServiceBot::Collaboration::ConversationNoteHtml.new(IMPORT_ENTIRE_CONVERSATION_PARAMS).call
      expect(response).to eq([])
    end

    it 'should return empty array if response body is empty' do
      allow_any_instance_of(ServiceBot::Collaboration::FetchConversations).to receive(:call).and_return(Faraday::Response.new(status: 200, body: {}))
      response = ServiceBot::Collaboration::ConversationNoteHtml.new(IMPORT_ENTIRE_CONVERSATION_PARAMS).call
      expect(response).to eq([])
    end
  end

  context 'when channel response is correct' do
    before(:each) do
      allow(AssetHelper).to receive(:cdn_url).and_return('http://dummy_cdn.com/asset1.png')
    end

    context 'when tool is ms_teams or slack' do
      it 'should fetch and return conversations if next cursor is empty' do
        allow_any_instance_of(ServiceBot::Collaboration::FetchConversations).to receive(:call).and_return(Faraday::Response.new(status: 200, body: FETCH_CONVERSATIONS_CHANNEL_RESPONSE_BODY_2.deep_dup))
        response = ServiceBot::Collaboration::ConversationNoteHtml.new(IMPORT_ENTIRE_CONVERSATION_PARAMS).call
        expect(response).to include(FETCH_CONVERSATIONS_HTML_BODY)

        allow_any_instance_of(ServiceBot::Collaboration::FetchConversations).to receive(:call).and_return(Faraday::Response.new(status: 200, body: FETCH_CONVERSATIONS_CHANNEL_RESPONSE_BODY_2.deep_dup))
        IMPORT_ENTIRE_CONVERSATION_PARAMS[:tool] = 'slack'
        response = ServiceBot::Collaboration::ConversationNoteHtml.new(IMPORT_ENTIRE_CONVERSATION_PARAMS).call
        expect(response).to include(FETCH_CONVERSATIONS_HTML_BODY)
        IMPORT_ENTIRE_CONVERSATION_PARAMS[:tool] = 'ms_teams'
      end
    end

    it 'should fetch and return conversations until next cursor is empty' do
      fetch_conversation_stub = instance_double(ServiceBot::Collaboration::FetchConversations)
      allow(ServiceBot::Collaboration::FetchConversations).to receive(:new).and_return(fetch_conversation_stub)
      allow(fetch_conversation_stub).to receive(:call).and_return((Faraday::Response.new(status: 200, body: FETCH_CONVERSATIONS_CHANNEL_RESPONSE_BODY_1.deep_dup)), (Faraday::Response.new(status: 200, body: FETCH_CONVERSATIONS_CHANNEL_RESPONSE_BODY_2.deep_dup)))
      response = ServiceBot::Collaboration::ConversationNoteHtml.new(IMPORT_ENTIRE_CONVERSATION_PARAMS).call
      expect(response).to include(FETCH_CONVERSATIONS_HTML_BODY).exactly(2).times
    end

    it 'should fetch and return conversations only 4 times if next cursor is not empty' do
      fetch_conversation_stub = instance_double(ServiceBot::Collaboration::FetchConversations)
      allow(ServiceBot::Collaboration::FetchConversations).to receive(:new).and_return(fetch_conversation_stub)
      allow(fetch_conversation_stub).to receive(:call).and_return(Faraday::Response.new(status: 200, body: FETCH_CONVERSATIONS_CHANNEL_RESPONSE_BODY_1.deep_dup), Faraday::Response.new(status: 200, body: FETCH_CONVERSATIONS_CHANNEL_RESPONSE_BODY_1.deep_dup), Faraday::Response.new(status: 200, body: FETCH_CONVERSATIONS_CHANNEL_RESPONSE_BODY_1.deep_dup), Faraday::Response.new(status: 200, body: FETCH_CONVERSATIONS_CHANNEL_RESPONSE_BODY_1.deep_dup))
      response = ServiceBot::Collaboration::ConversationNoteHtml.new(IMPORT_ENTIRE_CONVERSATION_PARAMS).call
      expect(response).to include(FETCH_CONVERSATIONS_HTML_BODY).exactly(4).times
    end

    it 'should not skip the conversation if body is empty but attachments are present' do
      allow_any_instance_of(ServiceBot::Collaboration::FetchConversations).to receive(:call).and_return(Faraday::Response.new(status: 200, body: FETCH_CONVERSATIONS_CHANNEL_RESPONSE_BODY_2.deep_dup))
      response = ServiceBot::Collaboration::ConversationNoteHtml.new(IMPORT_ENTIRE_CONVERSATION_PARAMS).call
      expect(response).to include(FETCH_CONVERSATIONS_HTML_BODY).exactly(1).times
      expect(response).to include(FETCH_CONVERSATIONS_HTML_ATTACHMENTS_BODY).exactly(2).times
    end

    it 'should skip the conversation if body and attachments are both empty' do
      mock_response_body = FETCH_CONVERSATIONS_CHANNEL_RESPONSE_BODY_2.deep_dup
      mock_response_body[:data][:items] << EMPTY_MSTEAMS_CONVERSATION
      allow_any_instance_of(ServiceBot::Collaboration::FetchConversations).to receive(:call).and_return(Faraday::Response.new(status: 200, body: mock_response_body))
      response = ServiceBot::Collaboration::ConversationNoteHtml.new(IMPORT_ENTIRE_CONVERSATION_PARAMS).call
      expect(response).to include(FETCH_CONVERSATIONS_HTML_BODY).exactly(1).times
      expect(response).to include(FETCH_CONVERSATIONS_HTML_ATTACHMENTS_BODY).exactly(2).times
    end

    it 'should skip the conversation if type key is present' do
      mock_response_body = FETCH_CONVERSATIONS_CHANNEL_RESPONSE_BODY_2.deep_dup
      mock_response_body[:data][:items] << EMPTY_MSTEAMS_CONVERSATION
      allow_any_instance_of(ServiceBot::Collaboration::FetchConversations).to receive(:call).and_return(Faraday::Response.new(status: 200, body: mock_response_body))
      response = ServiceBot::Collaboration::ConversationNoteHtml.new(IMPORT_ENTIRE_CONVERSATION_PARAMS).call
      expect(response).to include(FETCH_CONVERSATIONS_HTML_BODY).exactly(1).times
      expect(response).to include(FETCH_CONVERSATIONS_HTML_ATTACHMENTS_BODY).exactly(2).times
    end
  end

  context 'when total conversations cross the character limit' do
    it 'should restrict the number of conversations before crossing the character limit' do
      allow(AssetHelper).to receive(:cdn_url).and_return('http://dummy_cdn.com/asset1.png')
      original_const_value = ServiceBot::Collaboration::Constants::CONVERSATION_NOTE_CHARACTER_LIMIT_IN_BYTES
      ServiceBot::Collaboration::Constants.send(:remove_const, :CONVERSATION_NOTE_CHARACTER_LIMIT_IN_BYTES)
      ServiceBot::Collaboration::Constants.const_set(:CONVERSATION_NOTE_CHARACTER_LIMIT_IN_BYTES, 6000)
      fetch_conversation_stub = instance_double(ServiceBot::Collaboration::FetchConversations)

      allow(ServiceBot::Collaboration::FetchConversations).to receive(:new).and_return(fetch_conversation_stub)
      allow(fetch_conversation_stub).to receive(:call).and_return(Faraday::Response.new(status: 200, body: FETCH_CONVERSATIONS_CHANNEL_RESPONSE_BODY_1.deep_dup), Faraday::Response.new(status: 200, body: FETCH_CONVERSATIONS_CHANNEL_RESPONSE_BODY_1.deep_dup), Faraday::Response.new(status: 200, body: FETCH_CONVERSATIONS_CHANNEL_RESPONSE_BODY_1.deep_dup), Faraday::Response.new(status: 200, body: FETCH_CONVERSATIONS_CHANNEL_RESPONSE_BODY_2.deep_dup))
      response = ServiceBot::Collaboration::ConversationNoteHtml.new(IMPORT_ENTIRE_CONVERSATION_PARAMS).call
      expect(response).to include(FETCH_CONVERSATIONS_HTML_BODY).exactly(3).times

      ServiceBot::Collaboration::Constants.send(:remove_const, :CONVERSATION_NOTE_CHARACTER_LIMIT_IN_BYTES)
      ServiceBot::Collaboration::Constants.const_set(:CONVERSATION_NOTE_CHARACTER_LIMIT_IN_BYTES, original_const_value)
    end
  end
end

# frozen_string_literal: true
require 'rspec'
RSpec.describe ServiceBot::Collaboration::ConversationSummaryHandler do
  setup :activate_authlogic
  FETCH_CONVERSATIONS_CHANNEL_RESPONSE_BODY_FOR_SUMMARY = {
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
          'realm_message_id': '1695128729794',
          'body': '<FC_USER_NAME:May Marsh> Please check if the problem is solved',
          'sender': {
            'name': 'John Diego'
          },
          'edited': true,
          'attachments': [],
          'created_at': '2023-09-20T11:07:29.791Z'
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
        }
      ],
      'next_cursor': ''
    }
  }.with_indifferent_access

  before do
    @account.make_current
    @agent.make_current
    @params = {thread_id: 123, context: 'tickets', context_id: 123, tool: 'ms_teams'}
  end

  context 'when channel API returns empty response' do
    it 'should return no content response' do
      allow_any_instance_of(ServiceBot::Collaboration::FetchConversations).to receive(:call).and_return(Faraday::Response.new(status: 200, body: {}))
      response = ServiceBot::Collaboration::ConversationSummaryHandler.new(@params).call
      expect(response.status).to eq(204)
    end
  end

  context 'when channel API returns correct response' do
    it 'should start the summary generating request for ms teams' do
      allow(MarkdownUtils).to receive(:markdown_to_text).and_return('John Diego Looks like one of the central router is down. I had just reset the router. Router restart completed successfully. Confirming that there is no ~~outage~~ at\nblock B\nblock C\nblock D\nDorothy followed her through many of the beautiful rooms in her castle (http://www.dummy_page.com).\n', 'May Marsh Please check if the problem is solved', '')
      allow_any_instance_of(ServiceBot::Collaboration::FetchConversations).to receive(:call).and_return(Faraday::Response.new(status: 200, body: FETCH_CONVERSATIONS_CHANNEL_RESPONSE_BODY_FOR_SUMMARY.deep_dup))
      allow_any_instance_of(MlServiceProxy).to receive(:call).and_return(Faraday::Response.new(status: 202, body: { request_id: 'aasdf-asdf-asdf-asdf-asdf' }))
      response = ServiceBot::Collaboration::ConversationSummaryHandler.new(@params).call
      expect(response.status).to eq(202)
    end

    it 'should start the summary generating request for slack' do
      allow(MarkdownUtils).to receive(:markdown_to_text).and_return('John Diego Looks like one of the central router is down. I had just reset the router. Router restart completed successfully. Confirming that there is no ~~outage~~ at\nblock B\nblock C\nblock D\nDorothy followed her through many of the beautiful rooms in her castle (http://www.dummy_page.com).\n', 'May Marsh Please check if the problem is solved', '')
      allow_any_instance_of(ServiceBot::Collaboration::FetchConversations).to receive(:call).and_return(Faraday::Response.new(status: 200, body: FETCH_CONVERSATIONS_CHANNEL_RESPONSE_BODY_FOR_SUMMARY.deep_dup))
      allow_any_instance_of(MlServiceProxy).to receive(:call).and_return(Faraday::Response.new(status: 202, body: { request_id: 'aasdf-asdf-asdf-asdf-asdf' }))
      response = ServiceBot::Collaboration::ConversationSummaryHandler.new(@params.merge(tool: 'slack')).call
      expect(response.status).to eq(202)
    end

    it 'should break if the character limit is reached' do
      allow(MarkdownUtils).to receive(:markdown_to_text).and_return('John Diego Looks like one of the central router is down. I had just reset the router. Router restart completed successfully. Confirming that there is no ~~outage~~ at\nblock B\nblock C\nblock D\nDorothy followed her through many of the beautiful rooms in her castle (http://www.dummy_page.com).\n')
      allow_any_instance_of(ServiceBot::Collaboration::FetchConversations).to receive(:call).and_return(Faraday::Response.new(status: 200, body: FETCH_CONVERSATIONS_CHANNEL_RESPONSE_BODY_FOR_SUMMARY.deep_dup))
      allow_any_instance_of(MlServiceProxy).to receive(:call).and_return(Faraday::Response.new(status: 202, body: { request_id: 'aasdf-asdf-asdf-asdf-asdf' }))

      original_const_value = Ticket::FreddyTicketConstants::CONTEXTUAL_COLLAB_SUMMARY_CONTENT_BYTESIZE
      Ticket::FreddyTicketConstants.send(:remove_const, :CONTEXTUAL_COLLAB_SUMMARY_CONTENT_BYTESIZE)
      Ticket::FreddyTicketConstants.const_set(:CONTEXTUAL_COLLAB_SUMMARY_CONTENT_BYTESIZE, 330)

      response = ServiceBot::Collaboration::ConversationSummaryHandler.new(@params).safe_send(:stripped_conversations)
      expect(response.size).to eq(1)
      Ticket::FreddyTicketConstants.send(:remove_const, :CONTEXTUAL_COLLAB_SUMMARY_CONTENT_BYTESIZE)
      Ticket::FreddyTicketConstants.const_set(:CONTEXTUAL_COLLAB_SUMMARY_CONTENT_BYTESIZE, original_const_value)
    end
  end
end

# frozen_string_literal: true

require 'spec_helper'
RSpec.describe ServiceBot::Msteams::Notifications::TicketMeetingNotification do

  MEETING_NOTIFICATION_PARAMS = { initiator: 'Test user', meeting_title: 'Test meeting', meeting_url: 'https://teams.microsoft.com/l/meetup-join/19%3ameeting_ODdiOTYyMzgtODlhMi00ZWI1LThjNjQtMzQwYjY2MWM3Njhi%40thread.v2/0?context=%7b%22Tid%22%3a%226085bf2d-260b-471d-a3e0-126b934aebb3%22%2c%22Oid%22%3a%227265840f-4b17-4600-a76c-58813c86e402%22%7d', users_list: ['testuser@test.com'] }.with_indifferent_access

  MEETING_NOTIFICATION_RESPONSE = { api_version: '1.0' }.with_indifferent_access

  MEETING_NOTIFICATION_ERROR_PARAMS = { initiator: 'Test user', meeting_title: 'Test meeting', meeting_url: 'https://teams.microsoft.com/l/meetup-join/19%3ameeting_ODdiOTYyMzgtODlhMi00ZWI1LThjNjQtMzQwYjY2MWM3Njhi%40thread.v2/0?context=%7b%22Tid%22%3a%226085bf2d-260b-471d-a3e0-126b934aebb3%22%2c%22Oid%22%3a%227265840f-4b17-4600-a76c-58813c86e402%22%7d', users_list: ['dummyuser@test.com'] }.with_indifferent_access

  MEETING_NOTIFICATION_ERROR_RESPONSE = { status: 500, message: 'Internal Server Error: Freshchannel api failure Status code: 500 INTERNAL_SERVER_ERROR, Message :null, Detail: null', error: 'Internal Server Error', error_type: 'INTERNAL_SERVER_ERROR' }.with_indifferent_access

  context 'when ticket meeting notification is called' do
    it 'should send meeting notification to the user' do
      @agent.make_current
      query_url = "#{SERVICE_BOT_CONFIG[:freshconnect][:host]}/api/collab/v1/ext-messages"
      stub_request(:post, query_url).to_return(body: MEETING_NOTIFICATION_RESPONSE.to_json, status: 201, headers: { content_type: 'application/json' })
      response = ServiceBot::Msteams::Notifications::TicketMeetingNotification.new(MEETING_NOTIFICATION_PARAMS).call
      expect(response.first.status).to eq(201)
      expect(response.first.body).to eq(MEETING_NOTIFICATION_RESPONSE)
    end

    it 'should send error response if message is failed to send' do
      @agent.make_current
      query_url = "#{SERVICE_BOT_CONFIG[:freshconnect][:host]}/api/collab/v1/ext-messages"
      stub_request(:post, query_url).to_return(body: MEETING_NOTIFICATION_ERROR_RESPONSE.to_json, status: 500, headers: { content_type: 'application/json' })
      response = ServiceBot::Msteams::Notifications::TicketMeetingNotification.new(MEETING_NOTIFICATION_ERROR_PARAMS).call
      expect(response.first.status).to eq(500)
      expect(response.first.body).to eq(MEETING_NOTIFICATION_ERROR_RESPONSE)
    end
  end
end
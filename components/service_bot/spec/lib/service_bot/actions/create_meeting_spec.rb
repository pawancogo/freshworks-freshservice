# frozen_string_literal: true

require 'spec_helper'
RSpec.describe ServiceBot::Actions::CreateMeeting do
  setup :activate_authlogic

  CREATE_MEETING_PARAMS = { tool: 'ms_teams', title: 'Test Meeting', invitee_emails: ['agent1@test.com', 'agent2@test.com'], act_as: 'user' }.with_indifferent_access

  CREATE_MEETING_RESPONSE = { api_version: "1.0", data: { item: { join_url: 'https://teams.microsoft.com/l/meetup-join/19%3ameeting_ODdiOTYyMzgtODlhMi00ZWI1LThjNjQtMzQwYjY2MWM3Njhi%40thread.v2/0?context=%7b%22Tid%22%3a%226085bf2d-260b-471d-a3e0-126b934aebb3%22%2c%22Oid%22%3a%227265840f-4b17-4600-a76c-58813c86e402%22%7d', failed: %w(failed_email1@test.com failed_email2@test.com) } } }.with_indifferent_access

  CREATE_MEETING_ERROR_RESPONSE = { status: 500, message: 'Internal Server Error: Freshchannel api failure Status code: 500 INTERNAL_SERVER_ERROR, Message :null, Detail: null', error: 'Internal Server Error', error_type: 'INTERNAL_SERVER_ERROR' }.with_indifferent_access

  context 'when create meeting api is called' do
    it 'should return success status code with response' do
      @agent.make_current
      query_url = "#{SERVICE_BOT_CONFIG[:freshconnect][:host]}/api/collab/v1/ext-meeting"
      stub_request(:post, query_url).to_return(body: CREATE_MEETING_RESPONSE.to_json, status: 200, headers: { content_type: 'application/json' })
      response = ServiceBot::Actions::CreateMeeting.new(CREATE_MEETING_PARAMS).call
      expect(response.status).to eq(200)
      expect(response.body).to eq(CREATE_MEETING_RESPONSE)
    end

    it 'should return error response if any failure is happened on channels end' do
      @agent.make_current
      query_url = "#{SERVICE_BOT_CONFIG[:freshconnect][:host]}/api/collab/v1/ext-meeting"
      stub_request(:post, query_url).to_return(body: CREATE_MEETING_ERROR_RESPONSE.to_json, status: 500, headers: { content_type: 'application/json' })
      response = ServiceBot::Actions::CreateMeeting.new(CREATE_MEETING_PARAMS).call
      expect(response.status).to eq(500)
      expect(response.body).to eq(CREATE_MEETING_ERROR_RESPONSE)
    end
  end
end

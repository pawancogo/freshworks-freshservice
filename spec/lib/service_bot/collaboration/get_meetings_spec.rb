# frozen_string_literal: true
require 'spec_helper'
RSpec.describe ServiceBot::Collaboration::GetMeetings do
  setup :activate_authlogic
  include TicketHelper

  before_all do
    @ticket = create_ticket({subject: 'Test ticket for collab', status: Ticket::TicketField::TicketStatus::OPEN, requester_id: @agent.id})
  end

  GET_MEETING_PARAMS = {context: 'tickets', tool: 'ms_teams'}.with_indifferent_access

  GET_MEETING_RESPONSE_FOR_AGENT = { meetings: [ { meeting_link: 'https://teams.microsoft.com/l/meetup-join/19%3ameeting_ODdiOTYyMzgtODlhMi00ZWI1LThjNjQtMzQwYjY2MWM3Njhi%40thread.v2/0?context=%7b%22Tid%22%3a%226085bf2d-260b-471d-a3e0-126b934aebb3%22%2c%22Oid%22%3a%227265840f-4b17-4600-a76c-58813c86e402%22%7d', subject: 'Test Meeting',delete_access: true }] }

  GET_MEETING_RESPONSE_FOR_REQUESTER = { meetings: [ { meeting_link: 'https://teams.microsoft.com/l/meetup-join/19%3ameeting_ODdiOTYyMzgtODlhMi00ZWI1LThjNjQtMzQwYjY2MWM3Njhi%40thread.v2/0?context=%7b%22Tid%22%3a%226085bf2d-260b-471d-a3e0-126b934aebb3%22%2c%22Oid%22%3a%227265840f-4b17-4600-a76c-58813c86e402%22%7d', subject: 'Test Meeting',delete_access: false }] }

  describe 'when get meetings api is called' do
    context 'if meeting entry is present' do

      before(:each) do
        @meeting = Itil::CollabMeeting.new(channel: 'ms_teams', context: @ticket, subject: 'Test Meeting', link: 'https://teams.microsoft.com/l/meetup-join/19%3ameeting_ODdiOTYyMzgtODlhMi00ZWI1LThjNjQtMzQwYjY2MWM3Njhi%40thread.v2/0?context=%7b%22Tid%22%3a%226085bf2d-260b-471d-a3e0-126b934aebb3%22%2c%22Oid%22%3a%227265840f-4b17-4600-a76c-58813c86e402%22%7d')
      end

      it 'should return success status code with response if meeting is present for agent' do
        @agent.make_current
        @meeting.user = @agent
        @meeting.save
        GET_MEETING_RESPONSE_FOR_AGENT.dig(:meetings).first.merge!({meeting_id: @meeting.id})
        response = ServiceBot::Collaboration::GetMeetings.new(GET_MEETING_PARAMS.merge({context_id: @ticket.display_id})).call
        expect(response.status).to eq(:ok)
        expect(response.body).to eq(GET_MEETING_RESPONSE_FOR_AGENT)
      end

      it 'should return success status code with response of meeting entry if meeting is present for requester' do
        requester = add_new_user(@account, { active: true })
        requester.make_current
        @meeting.user = requester
        @meeting.save
        GET_MEETING_RESPONSE_FOR_REQUESTER.dig(:meetings).first.merge!({meeting_id: @meeting.id})
        response = ServiceBot::Collaboration::GetMeetings.new(GET_MEETING_PARAMS.merge({context_id: @ticket.display_id})).call
        expect(response.status).to eq(:ok)
        expect(response.body).to eq(GET_MEETING_RESPONSE_FOR_REQUESTER)
      end
    end

    context 'if meeting entry is not present' do
      it 'should return not found code if meeting is not present' do
        @agent.make_current
        response = ServiceBot::Collaboration::GetMeetings.new(GET_MEETING_PARAMS.merge({context_id: @ticket.display_id})).call
        expect(response.status).to eq(204)
      end
    end
  end
end

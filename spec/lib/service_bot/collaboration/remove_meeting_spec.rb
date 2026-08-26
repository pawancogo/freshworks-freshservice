# frozen_string_literal: true
require 'spec_helper'
RSpec.describe ServiceBot::Collaboration::RemoveMeeting do
  setup :activate_authlogic
  include TicketHelper

  before_all do
    @ticket = create_ticket({subject: 'Test ticket for collab', status: Ticket::TicketField::TicketStatus::OPEN, requester_id: @agent.id})
    @meeting = Itil::CollabMeeting.new(channel: 'ms_teams', context: @ticket, subject: 'Test Meeting', link: 'https://teams.microsoft.com/l/meetup-join/19%3ameeting_ODdiOTYyMzgtODlhMi00ZWI1LThjNjQtMzQwYjY2MWM3Njhi%40thread.v2/0?context=%7b%22Tid%22%3a%226085bf2d-260b-471d-a3e0-126b934aebb3%22%2c%22Oid%22%3a%227265840f-4b17-4600-a76c-58813c86e402%22%7d',user: @agent)
    @meeting.save
  end

  REMOVE_MEETING_PARAMS = {tool: 'ms_teams'}.with_indifferent_access

  context 'when remove meetings api is called' do
    it 'should delete entry if meeting entry is present' do
      @agent.make_current
      response = ServiceBot::Collaboration::RemoveMeeting.new(REMOVE_MEETING_PARAMS.merge({meeting_id: @meeting.id})).call
      expect(response.status).to eq(204)
    end

    it 'should throw error message if destroy is failed' do
      @agent.make_current
      allow_any_instance_of(Itil::CollabMeeting).to(receive(:destroy).and_return(false))
      response = ServiceBot::Collaboration::RemoveMeeting.new(REMOVE_MEETING_PARAMS.merge({meeting_id: @meeting.id})).call
      expect(response.status).to eq(500)
    end
  end
end

# frozen_string_literal: true

require 'spec_helper'
RSpec.describe ServiceBot::Msteams::Collaboration::CreateMeetingWithUsers do
  setup :activate_authlogic
  include TicketHelper

  before_all do
    @ticket = create_ticket({subject: 'Test ticket for collab', status: Ticket::TicketField::TicketStatus::OPEN, requester_id: @agent.id})
  end

  CREATE_MEETING_WITH_USERS_PARAMS = { tool: 'ms_teams', title: 'Test Meeting', agent_ids: [7], agent_emails: %w(failed_email1@test.com failed_email2@test.com), context: 'tickets', context_id: '123' }.with_indifferent_access

  CREATE_MEETING_WITH_USERS_WITHOUT_AGENT_IDS_PARAMS = { tool: 'ms_teams', title: 'Test Meeting', agent_emails: %w(agent1@test.com agent2@test.com), context: 'tickets', context_id: '123' }.with_indifferent_access

  CREATE_MEETING_WITH_USERS_VALID_AGENT_IDS_PARAMS = { tool: 'ms_teams', title: 'Test Meeting', agent_ids: [1], agent_emails: %w(agent1@test.com agent2@test.com), context: 'tickets', context_id: '123' }.with_indifferent_access

  CREATE_MEETING_WITH_USERS_WITH_EMPTY_AGENT_IDS_PARAMS = { tool: 'ms_teams', title: 'Test Meeting', agent_ids: [], agent_emails: %w(agent1@test.com agent2@test.com), context: 'tickets', context_id: '123' }.with_indifferent_access

  CREATE_MEETING_RESPONSE = { api_version: '1.0', data: { item: { joinUrl: 'https://teams.microsoft.com/l/meetup-join/19%3ameeting_ODdiOTYyMzgtODlhMi00ZWI1LThjNjQtMzQwYjY2MWM3Njhi%40thread.v2/0?context=%7b%22Tid%22%3a%226085bf2d-260b-471d-a3e0-126b934aebb3%22%2c%22Oid%22%3a%227265840f-4b17-4600-a76c-58813c86e402%22%7d', failed: %w(failed_email1@test.com failed_email2@test.com) } } }.with_indifferent_access

  CREATE_MEETING_RESPONSE_WITHOUT_FAILED_USERS = { api_version: '1.0', data: { item: { joinUrl: 'https://teams.microsoft.com/l/meetup-join/19%3ameeting_ODdiOTYyMzgtODlhMi00ZWI1LThjNjQtMzQwYjY2MWM3Njhi%40thread.v2/0?context=%7b%22Tid%22%3a%226085bf2d-260b-471d-a3e0-126b934aebb3%22%2c%22Oid%22%3a%227265840f-4b17-4600-a76c-58813c86e402%22%7d', failed: [] } } }.with_indifferent_access

  CREATE_MEETING_RESPONSE_WITH_FAILED_USERS = { api_version: '1.0', data: { item: { joinUrl: 'https://teams.microsoft.com/l/meetup-join/19%3ameeting_ODdiOTYyMzgtODlhMi00ZWI1LThjNjQtMzQwYjY2MWM3Njhi%40thread.v2/0?context=%7b%22Tid%22%3a%226085bf2d-260b-471d-a3e0-126b934aebb3%22%2c%22Oid%22%3a%227265840f-4b17-4600-a76c-58813c86e402%22%7d', failed: %w(agent1@test.com agent2@test.com) } } }.with_indifferent_access

  CREATE_MEETING_ERROR_RESPONSE = { status: 500, message: 'Internal Server Error: Freshchannel api failure Status code: 500 INTERNAL_SERVER_ERROR, Message :null, Detail: null', error: 'Internal Server Error', error_type: 'INTERNAL_SERVER_ERROR' }.with_indifferent_access

  BLUEPRINT_MOCK_RESPONSE = { meeting_id: 1, meeting_link: 'https://teams.microsoft.com/l/meetup-join/19%3ameeting_ODdiOTYyMzgtODlhMi00ZWI1LThjNjQtMzQwYjY2MWM3Njhi%40thread.v2/0?context=%7b%22Tid%22%3a%226085bf2d-260b-471d-a3e0-126b934aebb3%22%2c%22Oid%22%3a%227265840f-4b17-4600-a76c-58813c86e402%22%7d', subject: 'Test Meeting', delete_access: true }.with_indifferent_access

  CREATE_MEETING_WITH_USERS_RESPONSE = { api_version: '1.0', data: { item: { meeting_id: 1, meeting_link: 'https://teams.microsoft.com/l/meetup-join/19%3ameeting_ODdiOTYyMzgtODlhMi00ZWI1LThjNjQtMzQwYjY2MWM3Njhi%40thread.v2/0?context=%7b%22Tid%22%3a%226085bf2d-260b-471d-a3e0-126b934aebb3%22%2c%22Oid%22%3a%227265840f-4b17-4600-a76c-58813c86e402%22%7d',subject: 'Test Meeting',delete_access: true, failed: %w(failed_email1@test.com failed_email2@test.com)} } }.with_indifferent_access

  CREATE_MEETING_WITH_USERS_RESPONSE_WITHOUT_FAILED_USERS = { api_version: '1.0', data: { item: { meeting_id: 1, meeting_link: 'https://teams.microsoft.com/l/meetup-join/19%3ameeting_ODdiOTYyMzgtODlhMi00ZWI1LThjNjQtMzQwYjY2MWM3Njhi%40thread.v2/0?context=%7b%22Tid%22%3a%226085bf2d-260b-471d-a3e0-126b934aebb3%22%2c%22Oid%22%3a%227265840f-4b17-4600-a76c-58813c86e402%22%7d',subject: 'Test Meeting',delete_access: true, failed: []} } }.with_indifferent_access

  CREATE_MEETING_WITH_USERS_RESPONSE_WITH_FAILED_USERS = { api_version: '1.0', data: { item: { meeting_id: 1, meeting_link: 'https://teams.microsoft.com/l/meetup-join/19%3ameeting_ODdiOTYyMzgtODlhMi00ZWI1LThjNjQtMzQwYjY2MWM3Njhi%40thread.v2/0?context=%7b%22Tid%22%3a%226085bf2d-260b-471d-a3e0-126b934aebb3%22%2c%22Oid%22%3a%227265840f-4b17-4600-a76c-58813c86e402%22%7d',subject: 'Test Meeting',delete_access: true, failed: %w(agent1@test.com agent2@test.com)} } }.with_indifferent_access

  CREATE_MEETING_WITH_USERS_ERROR_RESPONSE = {error: 'Error in saving data'}

  context 'when create meeting with users api is called' do
    it 'should return success status code with response' do
      @agent.make_current
      query_url = "#{SERVICE_BOT_CONFIG[:freshconnect][:host]}/api/collab/v1/ext-meeting"
      allow(Account.current.tickets).to receive(:find_by).and_return(@ticket)
      allow(Itil::CollabMeetingBlueprint).to receive(:render_as_hash).and_return(BLUEPRINT_MOCK_RESPONSE)
      stub_request(:post, query_url).to_return(body: CREATE_MEETING_RESPONSE.to_json, status: 200, headers: { content_type: 'application/json' })
      response = ServiceBot::Msteams::Collaboration::CreateMeetingWithUsers.new(CREATE_MEETING_WITH_USERS_PARAMS).call
      expect(response.status).to eq(200)
      expect(response.body).to eq(CREATE_MEETING_WITH_USERS_RESPONSE)
    end

    it 'should return success status code with response if agent_id is not present' do
      @agent.make_current
      query_url = "#{SERVICE_BOT_CONFIG[:freshconnect][:host]}/api/collab/v1/ext-meeting"
      allow(Account.current.tickets).to receive(:find_by).and_return(@ticket)
      allow(Itil::CollabMeetingBlueprint).to receive(:render_as_hash).and_return(BLUEPRINT_MOCK_RESPONSE)
      stub_request(:post, query_url).to_return(body: CREATE_MEETING_RESPONSE_WITHOUT_FAILED_USERS.to_json, status: 200, headers: { content_type: 'application/json' })
      response = ServiceBot::Msteams::Collaboration::CreateMeetingWithUsers.new(CREATE_MEETING_WITH_USERS_WITHOUT_AGENT_IDS_PARAMS).call
      expect(response.status).to eq(200)
      expect(response.body).to eq(CREATE_MEETING_WITH_USERS_RESPONSE_WITHOUT_FAILED_USERS)
    end

    it 'should only returns success state by fetching agent email from agent id' do
      @agent.make_current
      query_url = "#{SERVICE_BOT_CONFIG[:freshconnect][:host]}/api/collab/v1/ext-meeting"
      allow(Account.current.tickets).to receive(:find_by).and_return(@ticket)
      allow(Itil::CollabMeetingBlueprint).to receive(:render_as_hash).and_return(BLUEPRINT_MOCK_RESPONSE)
      stub_request(:post, query_url).to_return(body: CREATE_MEETING_RESPONSE_WITH_FAILED_USERS.to_json, status: 200, headers: { content_type: 'application/json' })
      response = ServiceBot::Msteams::Collaboration::CreateMeetingWithUsers.new(CREATE_MEETING_WITH_USERS_VALID_AGENT_IDS_PARAMS).call
      expect(response.status).to eq(200)
      expect(response.body).to eq(CREATE_MEETING_WITH_USERS_RESPONSE_WITH_FAILED_USERS)
    end

    it 'should only create meeting without sending user notification as all the invitees have failed' do
      @agent.make_current
      query_url = "#{SERVICE_BOT_CONFIG[:freshconnect][:host]}/api/collab/v1/ext-meeting"
      allow(Account.current.tickets).to receive(:find_by).and_return(@ticket)
      allow(Itil::CollabMeetingBlueprint).to receive(:render_as_hash).and_return(BLUEPRINT_MOCK_RESPONSE)
      stub_request(:post, query_url).to_return(body: CREATE_MEETING_RESPONSE_WITH_FAILED_USERS.to_json, status: 200, headers: { content_type: 'application/json' })
      response = ServiceBot::Msteams::Collaboration::CreateMeetingWithUsers.new(CREATE_MEETING_WITH_USERS_WITH_EMPTY_AGENT_IDS_PARAMS).call
      expect(response.status).to eq(200)
      expect(response.body).to eq(CREATE_MEETING_WITH_USERS_RESPONSE_WITH_FAILED_USERS)
    end

    it 'should return error response if any failure is happened on create meeting api' do
      @agent.make_current
      query_url = "#{SERVICE_BOT_CONFIG[:freshconnect][:host]}/api/collab/v1/ext-meeting"
      stub_request(:post, query_url).to_return(body: CREATE_MEETING_ERROR_RESPONSE.to_json, status: 500, headers: { content_type: 'application/json' })
      response = ServiceBot::Msteams::Collaboration::CreateMeetingWithUsers.new(CREATE_MEETING_WITH_USERS_PARAMS).call
      expect(response.status).to eq(500)
      expect(response.body).to eq(CREATE_MEETING_ERROR_RESPONSE)
    end

    it 'should return error response if any failure is happened during create meeting entry save operation' do
      @agent.make_current
      query_url = "#{SERVICE_BOT_CONFIG[:freshconnect][:host]}/api/collab/v1/ext-meeting"
      allow(Account.current.tickets).to receive(:find_by).and_return(@ticket)
      allow_any_instance_of(Itil::CollabMeeting).to(receive(:save).and_return(false))
      allow_any_instance_of(Itil::CollabMeeting).to receive_message_chain(:errors, :full_messages).and_return('Error in saving data')
      stub_request(:post, query_url).to_return(body: CREATE_MEETING_RESPONSE.to_json, status: 200, headers: { content_type: 'application/json' })
      response = ServiceBot::Msteams::Collaboration::CreateMeetingWithUsers.new(CREATE_MEETING_WITH_USERS_PARAMS).call
      expect(response.status).to eq(500)
      expect(response.body).to eq(CREATE_MEETING_WITH_USERS_ERROR_RESPONSE)
    end
  end

  BLUEPRINT_MOCK_RESPONSE = {
    meeting_id: 1,
    meeting_link: 'https://teams.microsoft.com/l/meetup-join/19%3ameeting_ODdiOTYyMzgtODlhMi00ZWI1LThjNjQtMzQwYjY2MWM3Njhi%40thread.v2/0?context=%7b%22Tid%22%3a%226085bf2d-260b-471d-a3e0-126b934aebb3%22%2c%22Oid%22%3a%227265840f-4b17-4600-a76c-58813c86e402%22%7d',
    subject: 'Test Meeting',
    delete_access: true
  }.with_indifferent_access

  context 'when meeting_details method is called' do
    it 'returns the meeting details blueprint hash' do
      allow(Itil::CollabMeetingBlueprint).to receive(:render_as_hash).and_return(BLUEPRINT_MOCK_RESPONSE)
      context_item = double('context_item', meeting: @ticket)
      result = Itil::CollabMeetingBlueprint.render_as_hash(context_item.meeting, view: :meeting_notification)
      expect(result).to eq(BLUEPRINT_MOCK_RESPONSE)
      expect(Itil::CollabMeetingBlueprint).to have_received(:render_as_hash)
    end
  end

  context 'private method tests' do
    before do
      @agent.make_current
      @service = described_class.new(CREATE_MEETING_WITH_USERS_PARAMS)
      allow(Account.current.tickets).to receive(:find_by).and_return(@ticket)
    end

    describe '#meeting_params' do
      it 'constructs correct meeting parameters' do
        allow(@service).to receive(:get_invitee_emails).and_return(['test@example.com'])
        expected_params = {
          tool: 'ms_teams',
          title: 'Test Meeting',
          invitee_emails: ['test@example.com'],
          act_as: 'user'
        }
        expect(@service.send(:meeting_params)).to eq(expected_params)
      end
    end

    describe '#notification_params' do
      it 'constructs correct notification parameters' do
        allow(User.current).to receive(:name).and_return('Test Agent')
        allow(@service).to receive(:meeting_url).and_return('https://test-url.com')
        allow(@service).to receive(:notification_users_list).and_return(['success@test.com'])

        expected_params = {
          initiator: 'Test Agent',
          meeting_title: 'Test Meeting',
          meeting_url: 'https://test-url.com',
          users_list: ['success@test.com']
        }
        expect(@service.send(:notification_params)).to eq(expected_params)
      end
    end

    describe '#notification_users_list' do
      it 'returns list of successful users' do
        @service.instance_variable_set(:@response, Faraday::Response.new(body: CREATE_MEETING_RESPONSE))
        allow(@service).to receive(:get_invitee_emails).and_return(['success@test.com', 'failed_email1@test.com'])
        expect(@service.send(:notification_users_list)).to eq(['success@test.com'])
      end

      it 'returns empty array when all users failed' do
        @service.instance_variable_set(:@response, Faraday::Response.new(body: CREATE_MEETING_RESPONSE))
        allow(@service).to receive(:get_invitee_emails).and_return(['failed_email1@test.com', 'failed_email2@test.com'])
        expect(@service.send(:notification_users_list)).to be_empty
      end
    end

    describe '#failed_users' do
      it 'extracts failed users from response' do
        @service.instance_variable_set(:@response, Faraday::Response.new(body: CREATE_MEETING_RESPONSE))
        expect(@service.send(:failed_users)).to eq(['failed_email1@test.com', 'failed_email2@test.com'])
      end
    end

    describe '#meeting_url' do
      it 'extracts meeting URL from response' do
        @service.instance_variable_set(:@response, Faraday::Response.new(body: CREATE_MEETING_RESPONSE))
        expected_url = 'https://teams.microsoft.com/l/meetup-join/19%3ameeting_ODdiOTYyMzgtODlhMi00ZWI1LThjNjQtMzQwYjY2MWM3Njhi%40thread.v2/0?context=%7b%22Tid%22%3a%226085bf2d-260b-471d-a3e0-126b934aebb3%22%2c%22Oid%22%3a%227265840f-4b17-4600-a76c-58813c86e402%22%7d'
        expect(@service.send(:meeting_url)).to eq(expected_url)
      end
    end

    describe '#create_collab_meeting_entry' do
      before do
        allow(@service).to receive(:meeting_url).and_return('https://test-url.com')
        allow(@service).to receive(:context_item).and_return(@ticket)
      end

      it 'creates meeting entry with correct attributes' do
        meeting = @service.send(:create_collab_meeting_entry)
        expect(meeting).to be_a(Itil::CollabMeeting)
        expect(meeting.context).to eq(@ticket)
        expect(meeting.user).to eq(User.current)
        expect(meeting.channel).to eq('ms_teams')
        expect(meeting.subject).to eq('Test Meeting')
        expect(meeting.link).to eq('https://test-url.com')
      end
    end

    describe '#context_item' do
      it 'finds correct context item' do
        expect(@service.send(:context_item)).to eq(@ticket)
        expect(Account.current.tickets).to have_received(:find_by).with(display_id: '123')
      end
    end
  end
end

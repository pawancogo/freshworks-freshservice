# frozen_string_literal: true

require 'spec_helper'
RSpec.describe ServiceBot::Msteams::Collaboration::CreateCollaboration do
  setup :activate_authlogic
  include TicketHelper
  include Catalog::ItemHelper
  include AttachmentHelper

  before { @agent.make_current }
  before_all do
    @agent.make_current
    @ticket = create_ticket({subject: 'Test ticket for collab', status: Ticket::TicketField::TicketStatus::OPEN})
  end

  CREATE_COLLABORATION_PARAMS_MS_TEAMS = { context: 'tickets', context_id: 1234, tool: 'ms_teams', realm_channel_name: 'Head Office', realm_channel_id: '19:6c776589e5e8407eacf2e6d049d79b63@thread.tacv2',
                                           group_id: '7839866231326675754', realm_team_name: 'General', realm_team_id: 'deb05dfd-56e4-4e08-8a4e-3ed89d156e7e', group_parent_id: '2543'}.with_indifferent_access

  CREATE_COLLABORATION_INVALID_CONTEXT_PARAMS_MS_TEAMS = { context: 'change', context_id: 1234, tool: 'ms_teams', realm_channel_name: 'Head Office', realm_channel_id: '19:6c776589e5e8407eacf2e6d049d79b63@thread.tacv2',
                                           group_id: '7839866231326675754', realm_team_name: 'General', realm_team_id: 'deb05dfd-56e4-4e08-8a4e-3ed89d156e7e', group_parent_id: '2543'}.with_indifferent_access

  CREATE_COLLABORATION_BODY_MS_TEAMS = { data: { items: [{ id: '264199507887484928', conversation_id: 26499326, thread_id: 4000125525, created_at: '2023-04-25T04:58:05.079076Z' }] }, api_version: '1.0' }.with_indifferent_access

  CREATE_COLLABORATION_URL = "#{SERVICE_BOT_CONFIG[:freshconnect][:host]}/api/collab/v1/messages"

  ACCESS_DENIED_ERROR_BODY = { error_code: 'access_denied', message: ErrorConstants::ERROR_MESSAGES[:access_denied] }

  context 'when collab entry is not present' do
    it 'calls the post message api on channels' do
      allow_any_instance_of(ServiceBot::Actions::MessagePayloadFactory).to receive(:collaboration_payload).and_return('dummy')
      allow(Account.current.tickets).to receive(:find_by).and_return(@ticket)
      allow(@ticket.collabs).to receive(:find_by).and_return(nil)
      stub_request(:post, CREATE_COLLABORATION_URL).to_return(body: CREATE_COLLABORATION_BODY_MS_TEAMS.to_json, status: 200, headers: { content_type: 'application/json' })

      response = ServiceBot::Msteams::Collaboration::CreateCollaboration.new(CREATE_COLLABORATION_PARAMS_MS_TEAMS).call
      expect(response.status).to eq(200)
      expect(response.body).to eq(CREATE_COLLABORATION_BODY_MS_TEAMS)
    end

    context 'and agent have access to the ticket' do
      it 'calls the post message API on channels' do
        allow_any_instance_of(ServiceBot::Actions::MessagePayloadFactory).to receive(:collaboration_payload).and_return('dummy')
        allow(Account.current.tickets).to receive(:find_by).and_return(@ticket)
        allow_any_instance_of(User).to receive(:has_ticket_permission?).and_return(true)
        allow(@ticket.collabs).to receive(:find_by).and_return(nil)
        stub_request(:post, CREATE_COLLABORATION_URL).to_return(body: CREATE_COLLABORATION_BODY_MS_TEAMS.to_json, status: 200, headers: { content_type: 'application/json' })

        result = ServiceBot::Msteams::Collaboration::CreateCollaboration.new(CREATE_COLLABORATION_PARAMS_MS_TEAMS).call
        expect(result.body).to eq(CREATE_COLLABORATION_BODY_MS_TEAMS)
        expect(result.status).to eq(200)
      end
    end
  end

  context 'when collab entry is present' do
    before(:each) do
      @collab_mock = instance_double('Itil::Collab', present?: true, group_id: 2543, created_by: 678)
    end

    it 'calls the post message api on channels if collab entry is present' do
      allow_any_instance_of(ServiceBot::Actions::MessagePayloadFactory).to receive(:collaboration_payload).and_return('dummy')
      allow(Account.current.tickets).to receive(:find_by).and_return(@ticket)
      allow(@ticket.collabs).to receive(:find_by).and_return(@collab_mock)
      stub_request(:post, CREATE_COLLABORATION_URL).to_return(body: CREATE_COLLABORATION_BODY_MS_TEAMS.to_json, status: 200, headers: { content_type: 'application/json' })

      response = ServiceBot::Msteams::Collaboration::CreateCollaboration.new(CREATE_COLLABORATION_PARAMS_MS_TEAMS).call
      expect(response.status).to eq(200)
      expect(response.body).to eq(CREATE_COLLABORATION_BODY_MS_TEAMS)
    end

    context 'and agent have access to the ticket' do
      it 'calls the post message API on channels' do
        allow_any_instance_of(ServiceBot::Actions::MessagePayloadFactory).to receive(:collaboration_payload).and_return('dummy')
        allow(Account.current.tickets).to receive(:find_by).and_return(@ticket)
        allow_any_instance_of(User).to receive(:has_ticket_permission?).and_return(true)
        allow(@ticket.collabs).to receive(:find_by).and_return(@collab_mock)
        stub_request(:post, CREATE_COLLABORATION_URL).to_return(body: CREATE_COLLABORATION_BODY_MS_TEAMS.to_json, status: 200, headers: { content_type: 'application/json' })

        result = ServiceBot::Msteams::Collaboration::CreateCollaboration.new(CREATE_COLLABORATION_PARAMS_MS_TEAMS).call
        expect(result.body).to eq(CREATE_COLLABORATION_BODY_MS_TEAMS)
        expect(result.status).to eq(200)
      end
    end
  end
end

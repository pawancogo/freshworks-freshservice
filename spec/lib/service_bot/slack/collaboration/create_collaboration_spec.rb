# frozen_string_literal: true

require 'spec_helper'
RSpec.describe ServiceBot::Slack::Collaboration::CreateCollaboration do
  setup :activate_authlogic
  include TicketHelper
  include Catalog::ItemHelper
  include AttachmentHelper

  before { @agent.make_current }
  before_all do
    @agent.make_current
    @ticket = create_ticket({subject: 'Test ticket for collab', status: Ticket::TicketField::TicketStatus::OPEN})
  end

  CREATE_COLLABORATION_PARAMS_SLACK_INCIDENT = { context: 'tickets', context_id: 1234, tool: 'slack', realm_channel_name: 'slack-integration', group_id: '7839866231326695878', channel_type: 'PRIVATE', adaptive_card_template: 'incident_ticket_collaboration'}.with_indifferent_access

  CREATE_COLLABORATION_INVALID_CONTEXT_PARAMS_SLACK_INCIDENT = { context: 'change', context_id: 1234, tool: 'slack', realm_channel_name: 'slack-integration', group_id: '7839866231326695878', channel_type: 'PRIVATE', adaptive_card_template: 'incident_ticket_collaboration'}.with_indifferent_access

  CREATE_COLLABORATION_PARAMS_SLACK_SERVICE_REQUEST = { context: 'tickets', context_id: 1234, tool: 'slack', realm_channel_name: 'general', group_id: '7839866231326696745', channel_type: 'PUBLIC', adaptive_card_template: 'sr_ticket_collaboration'}.with_indifferent_access

  CREATE_COLLABORATION_INVALID_CONTEXT_PARAMS_SLACK_SERVICE_REQUEST = { context: 'change', context_id: 1234, tool: 'slack', realm_channel_name: 'general', group_id: '7839866231326696745', channel_type: 'PUBLIC', adaptive_card_template: 'sr_ticket_collaboration'}.with_indifferent_access

  CREATE_COLLABORATION_BODY_SLACK = { data: { items: [{ id: '271457039356317696', conversation_id: 27083746, thread_id: 4000143267, created_at: '2023-07-14T07:33:26.441530Z' }, { id: '271457039557648384', conversation_id: 27083746, thread_id: 4000143267, created_at: '2023-07-14T07:33:26.633141Z' }] }, api_version: '1.0' }.with_indifferent_access

  CHANNELS_USER_SLACK_WITH_RESPONSE = {data: {item: {realms: { slack: {profile_image_url: 'https://testslack.slack-edge.com/T05E63V982U-U05G8C79771-g5afa356a344-72'}}}}}.with_indifferent_access

  CHANNELS_USER_SLACK_WITHOUT_RESPONSE = {data: {item: {realms: { slack: {}}}}}.with_indifferent_access

  CREATE_COLLABORATION_URL = "#{SERVICE_BOT_CONFIG[:freshconnect][:host]}/api/collab/v1/messages"

  CHANNELS_USERS_QUERY_URL = "#{SERVICE_BOT_CONFIG[:freshconnect][:host]}/api/ypages/v1/users/-"

  ACCESS_DENIED_ERROR_BODY = { error_code: 'access_denied', message: ErrorConstants::ERROR_MESSAGES[:access_denied] }

  def create_service_request_with_custom_fields_and_attachments
    category = create_service_category
    @ticket = create_ticket({subject: 'Test ticket for collab service request', status: Ticket::TicketField::TicketStatus::OPEN, ticket_type: 'Service Request' })
    create_helpdesk_ticket_attachment(@ticket.id)
    item = create_service_item_with_custom_fields(category.id, { label_value: [:number, :decimal, :checkbox], name: 'Dell laptop' })
    req_data = { item.fields.first.name => 123, item.fields.second.name => '123.45', item.fields.last.name => '1' }
    requested_item = create_catalog_requested_item(@ticket.id, item.id, 1)
    requested_item.requested_item_value_attributes = req_data
    requested_item.save
    @ticket
  end

  context 'post message api call for incident ' do
    context 'when collab entry is not present' do
      it 'calls the post message api on channels if due by is not present' do
        allow_any_instance_of(ServiceBot::Actions::MessagePayloadFactory).to receive(:collaboration_payload_slack).and_return('dummy')
        allow(Account.current.tickets).to receive(:find_by).and_return(@ticket)
        allow(@ticket.collabs).to receive(:find_by).and_return(nil)
        allow(@ticket).to receive(:due_by).and_return(nil)
        stub_request(:post, CREATE_COLLABORATION_URL).to_return(body: CREATE_COLLABORATION_BODY_SLACK.to_json, status: 200, headers: { content_type: 'application/json' })

        response = ServiceBot::Slack::Collaboration::CreateCollaboration.new(CREATE_COLLABORATION_PARAMS_SLACK_INCIDENT).call
        expect(response.status).to eq(200)
        expect(response.body).to eq(CREATE_COLLABORATION_BODY_SLACK)
      end

      context 'and agent have access to the ticket' do
        it 'calls the post message API on channels' do
          allow_any_instance_of(ServiceBot::Actions::MessagePayloadFactory).to receive(:collaboration_payload).and_return('dummy')
          allow(Account.current.tickets).to receive(:find_by).and_return(@ticket)
          allow_any_instance_of(User).to receive(:has_ticket_permission?).and_return(true)
          allow(@ticket.collabs).to receive(:find_by).and_return(false)
          allow(@ticket).to receive(:due_by).and_return(nil)
          stub_request(:post, CREATE_COLLABORATION_URL).to_return(body: CREATE_COLLABORATION_BODY_SLACK.to_json, status: 200, headers: { content_type: 'application/json' })

          result = ServiceBot::Slack::Collaboration::CreateCollaboration.new(CREATE_COLLABORATION_PARAMS_SLACK_INCIDENT).call
          expect(result.body).to eq(CREATE_COLLABORATION_BODY_SLACK)
          expect(result.status).to eq(200)
        end
      end
    end

    context 'when collab entry is present' do
      before(:each) do
        @collab_mock = instance_double('Itil::Collab', present?: true, group_id: 2543, created_by: 678)
      end

      it 'calls the post message api on channels if due by is present' do
        allow_any_instance_of(ServiceBot::Actions::MessagePayloadFactory).to receive(:collaboration_payload_slack).and_return('dummy')
        allow(Account.current.tickets).to receive(:find_by).and_return(@ticket)
        allow(@ticket).to receive(:due_by).and_return(@ticket.due_by - 1.year)
        allow(@ticket.collabs).to receive(:find_by).and_return(@collab_mock)
        stub_request(:post, CREATE_COLLABORATION_URL).to_return(body: CREATE_COLLABORATION_BODY_SLACK.to_json, status: 200, headers: { content_type: 'application/json' })

        response = ServiceBot::Slack::Collaboration::CreateCollaboration.new(CREATE_COLLABORATION_PARAMS_SLACK_INCIDENT).call
        expect(response.status).to eq(200)
        expect(response.body).to eq(CREATE_COLLABORATION_BODY_SLACK)
      end

      context 'and agent have access to the ticket' do
        it 'calls the post message API on channels' do
          allow_any_instance_of(ServiceBot::Actions::MessagePayloadFactory).to receive(:collaboration_payload).and_return('dummy')
          allow(Account.current.tickets).to receive(:find_by).and_return(@ticket)
          allow_any_instance_of(User).to receive(:has_ticket_permission?).and_return(true)
          allow(@ticket).to receive(:due_by).and_return(@ticket.due_by - 1.year)
          allow(@ticket.collabs).to receive(:find_by).and_return(@collab_mock)
          stub_request(:post, CREATE_COLLABORATION_URL).to_return(body: CREATE_COLLABORATION_BODY_SLACK.to_json, status: 200, headers: { content_type: 'application/json' })

          result = ServiceBot::Slack::Collaboration::CreateCollaboration.new(CREATE_COLLABORATION_PARAMS_SLACK_INCIDENT).call
          expect(result.body).to eq(CREATE_COLLABORATION_BODY_SLACK)
          expect(result.status).to eq(200)
        end
      end
    end
  end

  context 'post message api call for service request' do
    context 'when collab entry is not present' do
      it 'calls the post message api on channels if slack user is part of workspace with response' do
        allow_any_instance_of(ServiceBot::Actions::MessagePayloadFactory).to receive(:collaboration_payload_slack).and_return('dummy')
        allow_any_instance_of(Itil::Collab).to receive(:present?).and_return(false)
        allow(Account.current.tickets).to receive(:find_by).and_return(create_service_request_with_custom_fields_and_attachments)

        stub_request(:post, CREATE_COLLABORATION_URL).to_return(body: CREATE_COLLABORATION_BODY_SLACK.to_json, status: 200, headers: { content_type: 'application/json' })
        stub_request(:get, CHANNELS_USERS_QUERY_URL).with(query: { email: @ticket.requested_for_user.email }).to_return(body: CHANNELS_USER_SLACK_WITH_RESPONSE .to_json, status: 200, headers: { content_type: 'application/json' })

        response = ServiceBot::Slack::Collaboration::CreateCollaboration.new(CREATE_COLLABORATION_PARAMS_SLACK_SERVICE_REQUEST).call
        expect(response.status).to eq(200)
        expect(response.body).to eq(CREATE_COLLABORATION_BODY_SLACK)
      end
    end

    context 'when collab entry is present' do
      it 'calls the post message api on channels if slack user is part of workspace without response' do
        allow_any_instance_of(ServiceBot::Actions::MessagePayloadFactory).to receive(:collaboration_payload_slack).and_return('dummy')
        allow_any_instance_of(Itil::Collab).to receive(:present?).and_return(true)
        allow(Account.current.tickets).to receive(:find_by).and_return(create_service_request_with_custom_fields_and_attachments)

        stub_request(:post, CREATE_COLLABORATION_URL).to_return(body: CREATE_COLLABORATION_BODY_SLACK.to_json, status: 200, headers: { content_type: 'application/json' })
        stub_request(:get, CHANNELS_USERS_QUERY_URL).with(query: { email: @ticket.requested_for_user.email }).to_return(body: CHANNELS_USER_SLACK_WITHOUT_RESPONSE .to_json, status: 200, headers: { content_type: 'application/json' })

        response = ServiceBot::Slack::Collaboration::CreateCollaboration.new(CREATE_COLLABORATION_PARAMS_SLACK_SERVICE_REQUEST).call
        expect(response.status).to eq(200)
        expect(response.body).to eq(CREATE_COLLABORATION_BODY_SLACK)
      end

      it 'calls the post message api on channels if slack user is not part of workspace' do
        allow_any_instance_of(ServiceBot::Actions::MessagePayloadFactory).to receive(:collaboration_payload_slack).and_return('dummy')
        allow_any_instance_of(Itil::Collab).to receive(:present?).and_return(true)
        allow(Account.current.tickets).to receive(:find_by).and_return(create_service_request_with_custom_fields_and_attachments)

        stub_request(:post, CREATE_COLLABORATION_URL).to_return(body: CREATE_COLLABORATION_BODY_SLACK.to_json, status: 200, headers: { content_type: 'application/json' })

        response = ServiceBot::Slack::Collaboration::CreateCollaboration.new(CREATE_COLLABORATION_PARAMS_SLACK_SERVICE_REQUEST).call
        expect(response.status).to eq(200)
        expect(response.body).to eq(CREATE_COLLABORATION_BODY_SLACK)
      end

      it 'calls the post message api on channels if requested for user name is nil' do
        allow_any_instance_of(ServiceBot::Actions::MessagePayloadFactory).to receive(:collaboration_payload_slack).and_return('dummy')
        allow_any_instance_of(Itil::Collab).to receive(:present?).and_return(true)
        allow(Account.current.tickets).to receive(:find_by).and_return(create_service_request_with_custom_fields_and_attachments)
        allow(@ticket).to receive(:save).and_return(false)
        allow(@ticket.requested_for_user).to receive(:name).and_return(nil)

        stub_request(:post, CREATE_COLLABORATION_URL).to_return(body: CREATE_COLLABORATION_BODY_SLACK.to_json, status: 200, headers: { content_type: 'application/json' })

        response = ServiceBot::Slack::Collaboration::CreateCollaboration.new(CREATE_COLLABORATION_PARAMS_SLACK_SERVICE_REQUEST).call
        expect(response.status).to eq(200)
        expect(response.body).to eq(CREATE_COLLABORATION_BODY_SLACK)
      end

      it 'calls the post message api on channels if requested for user is nil' do
        allow_any_instance_of(ServiceBot::Actions::MessagePayloadFactory).to receive(:collaboration_payload_slack).and_return('dummy')
        allow_any_instance_of(Itil::Collab).to receive(:present?).and_return(true)
        allow(Account.current.tickets).to receive(:find_by).and_return(create_service_request_with_custom_fields_and_attachments)
        allow_any_instance_of(Helpdesk::Ticket).to receive(:requested_for_user).and_return(nil)
        allow(@ticket).to receive(:save).and_return(true)
        allow(@ticket.requested_for_user).to receive(:email).and_return(nil)

        stub_request(:post, CREATE_COLLABORATION_URL).to_return(body: CREATE_COLLABORATION_BODY_SLACK.to_json, status: 200, headers: { content_type: 'application/json' })

        response = ServiceBot::Slack::Collaboration::CreateCollaboration.new(CREATE_COLLABORATION_PARAMS_SLACK_SERVICE_REQUEST).call
        expect(response.status).to eq(200)
        expect(response.body).to eq(CREATE_COLLABORATION_BODY_SLACK)
      end
    end
  end

  context 'blueprint truncates the description of ticket' do

    it 'truncates the description' do
      long_description = Faker::Lorem.paragraph(sentence_count: 3010)
      ticket_with_long_description = create_ticket({subject: 'Test ticket for collab', description: long_description, status: Ticket::TicketField::TicketStatus::OPEN})
      expect(ticket_with_long_description.description.size).to be > 3000
      ticket_hash = Ticket::TicketBlueprint.render_as_hash(ticket_with_long_description, view: :service_bot_collab_ticket)
      expect(ticket_hash[:description].size).to eq(3000)
      ticket_hash = Ticket::TicketBlueprint.render_as_hash(ticket_with_long_description, view: :service_bot_collab_ticket_requester_show)
      expect(ticket_hash[:description].size).to eq(3000)
      ticket_hash = Ticket::TicketBlueprint.render_as_hash(ticket_with_long_description, view: :service_bot_collab_ticket_agent_show)
      expect(ticket_hash[:description].size).to eq(3000)
    end
  end
end

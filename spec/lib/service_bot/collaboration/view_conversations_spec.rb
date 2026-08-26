# frozen_string_literal: true
require 'spec_helper'
RSpec.describe ServiceBot::Collaboration::ViewConversations do
  setup :activate_authlogic
  include TicketHelper

  VIEW_CONVERSATIONS_PARAMS = { context: 'tickets', context_id: 909091, thread_id: 12345, tool: ServiceBot::Collaboration::Constants::MS_TEAMS_TOOL, next_cursor: nil }.with_indifferent_access
  VIEW_CONVERSTAIONS_CHANNEL_RESPONSE_BODY = {
    "api_version": "1.0",
    "data": {
      "items": [
        {
          "realm_message_id": "1695128729793",
          "body": "<FC_USER_NAME:John Diego> Looks like one of the *central router* is down. I had just reset the router.  Router restart completed successfully. Confirming that there is no ~~outage~~ at

1. block B
2. block C
3. block D

> Dorothy followed her through many of the beautiful rooms in her castle.",
          "sender": {
            "name": "Thomas Fuller"
          },
          "edited": true,
          "attachments": [
            {
              "content_url": "https://4p7vwv.sharepoint.com/sites/MSFT/Shared Documents/General/Reset_process.mov",
              "name": "Reset_process.mov"
            }
          ],
          "created_at": "2023-09-19T11:07:29.791Z"
        }
      ],
      "next_cursor": ""
    }
  }.with_indifferent_access
  VIEW_CONVERSATIONS_ERROR_RESPONSE = { error: 'Product account not found' }

  VIEW_CONVERSATIONS_HTML_BODY = "<p><strong style=\"color: #12344D;\">John Diego</strong> Looks like one of the <em>central router</em> is down. I had just reset the router.  Router restart completed successfully. Confirming that there is no <del>outage</del> at</p>\n<ol style=\"padding-left: 15px;\"><li>block B</li>\n<li>block C</li>\n<li>block D</li>\n</ol>\n<blockquote>\n<p>Dorothy followed her through many of the beautiful rooms in her castle.</p>\n</blockquote>\n"

  before { @agent.make_current }
  before_all do
    @agent.make_current
    @ticket = create_ticket({subject: 'Test ticket for collab', status: Ticket::TicketField::TicketStatus::OPEN})
  end

  after do
    @ticket.destroy
  end

  context 'when the ticket is found' do
    context 'when collab entry is present' do
      context 'when the response from channel is 200' do
        it 'should return the transformed response for ms teams after reversing' do
          stub_request(:get, ServiceBot::Collaboration::Constants::COLLAB_THREADS + "/#{VIEW_CONVERSATIONS_PARAMS[:thread_id]}" + ServiceBot::Collaboration::Constants::THREAD_EXTERNAL_REPLIES)
            .with(query: { limit: ServiceBot::Collaboration::Constants::THREAD_EXTERNAL_REPLIES_MAX_LIMIT, act_as: 'user' })
            .to_return(body: VIEW_CONVERSTAIONS_CHANNEL_RESPONSE_BODY.to_json, status: 200, headers: { content_type: 'application/json' })
          allow_any_instance_of(Helpdesk::Ticket).to receive(:collab).and_return({ dummy: true })

          response = ServiceBot::Collaboration::ViewConversations.new(VIEW_CONVERSATIONS_PARAMS.merge(context_id: @ticket.display_id)).call
          expect(response.status).to eq(200)
          expect(response.body.with_indifferent_access.dig(:data, :items, 0, :body)).to eq(VIEW_CONVERSATIONS_HTML_BODY)
        end

        it 'should return the transformed response for slack' do
          stub_request(:get, ServiceBot::Collaboration::Constants::COLLAB_THREADS + "/#{VIEW_CONVERSATIONS_PARAMS[:thread_id]}" + ServiceBot::Collaboration::Constants::THREAD_EXTERNAL_REPLIES)
            .with(query: { limit: ServiceBot::Collaboration::Constants::THREAD_EXTERNAL_REPLIES_MAX_LIMIT, act_as: 'bot' })
            .to_return(body: VIEW_CONVERSTAIONS_CHANNEL_RESPONSE_BODY.to_json, status: 200, headers: { content_type: 'application/json' })
          allow_any_instance_of(Helpdesk::Ticket).to receive(:collab).and_return({ dummy: true })

          response = ServiceBot::Collaboration::ViewConversations.new(VIEW_CONVERSATIONS_PARAMS.merge({ context_id: @ticket.display_id, tool: 'slack' })).call
          expect(response.status).to eq(200)
          expect(response.body.with_indifferent_access.dig(:data, :items, 0, :body)).to eq(VIEW_CONVERSATIONS_HTML_BODY)
        end
      end

      it 'should return the response from channel if status is not 200' do
        stub_request(:get, ServiceBot::Collaboration::Constants::COLLAB_THREADS + "/#{VIEW_CONVERSATIONS_PARAMS[:thread_id]}" + ServiceBot::Collaboration::Constants::THREAD_EXTERNAL_REPLIES)
          .with(query: { limit: ServiceBot::Collaboration::Constants::THREAD_EXTERNAL_REPLIES_MAX_LIMIT, act_as: 'user' })
          .to_return(body: VIEW_CONVERSATIONS_ERROR_RESPONSE.to_json, status: 400, headers: { content_type: 'application/json' })
        allow_any_instance_of(Helpdesk::Ticket).to receive(:collab).and_return({ dummy: true })

        response = ServiceBot::Collaboration::ViewConversations.new(VIEW_CONVERSATIONS_PARAMS.merge(context_id: @ticket.display_id)).call
        expect(response.status).to eq(400)
        expect(response.body).to match_json_expression(VIEW_CONVERSATIONS_ERROR_RESPONSE)
      end

      it 'should return the response from channel if data or items is missing' do
        stub_request(:get, ServiceBot::Collaboration::Constants::COLLAB_THREADS + "/#{VIEW_CONVERSATIONS_PARAMS[:thread_id]}" + ServiceBot::Collaboration::Constants::THREAD_EXTERNAL_REPLIES)
          .with(query: { limit: ServiceBot::Collaboration::Constants::THREAD_EXTERNAL_REPLIES_MAX_LIMIT, act_as: 'user' })
          .to_return(body: { success: true }.to_json, status: 200, headers: { content_type: 'application/json' })
        allow_any_instance_of(Helpdesk::Ticket).to receive(:collab).and_return({ dummy: true })

        response = ServiceBot::Collaboration::ViewConversations.new(VIEW_CONVERSATIONS_PARAMS.merge(context_id: @ticket.display_id)).call
        expect(response.status).to eq(200)
        expect(response.body).to match_json_expression({ success: true })
      end

      it 'should pass cursor in query_params if present' do
        stub_request(:get, ServiceBot::Collaboration::Constants::COLLAB_THREADS + "/#{VIEW_CONVERSATIONS_PARAMS[:thread_id]}" + ServiceBot::Collaboration::Constants::THREAD_EXTERNAL_REPLIES)
          .with(query: { cursor: 123456789, limit: ServiceBot::Collaboration::Constants::THREAD_EXTERNAL_REPLIES_MAX_LIMIT, act_as: 'user' })
          .to_return(body: VIEW_CONVERSTAIONS_CHANNEL_RESPONSE_BODY.to_json, status: 200, headers: { content_type: 'application/json' })
        allow_any_instance_of(Helpdesk::Ticket).to receive(:collab).and_return({ dummy: true })

        response = ServiceBot::Collaboration::ViewConversations.new(VIEW_CONVERSATIONS_PARAMS.merge({ context_id: @ticket.display_id, next_cursor: 123456789 })).call
        expect(response.status).to eq(200)
        expect(response.body['data']['items'][0]['body']).to eq(VIEW_CONVERSATIONS_HTML_BODY)
      end
    end
  end
end

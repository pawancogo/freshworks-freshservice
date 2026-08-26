# frozen_string_literal: true
require 'spec_helper'
RSpec.describe ServiceBot::Collaboration::RemoveThread do
  setup :activate_authlogic
  include TicketHelper

  before { @agent.make_current }
  before_all do
    @agent.make_current
    @ticket = create_ticket({subject: 'Test ticket for collab', status: Ticket::TicketField::TicketStatus::OPEN, requester_id: @agent.id})
    @ticket.collabs.build(user: @agent, context: @ticket, group_id: 123)
    @ticket.collabs.build(channel: 'slack', user: @agent, context: @ticket, group_id: 456)
  end

  REMOVE_THREAD_PARAMS_MS_TEAMS = {context: 'tickets', tool: 'ms_teams', group_id: 123, thread_id: 12345 }.with_indifferent_access

  REMOVE_THREAD_PARAMS_SLACK = {context: 'tickets', tool: 'slack', group_id: 456, thread_id: 54321 }.with_indifferent_access

  REMOVE_THREAD_SUCCESS_RESPONSE = { api_version: '1.0' }.with_indifferent_access

  REMOVE_THREAD_ERROR_RESPONSE = {status: 500, message: 'Error occured during thread removal', error: 'Internal Server Error'}.with_indifferent_access

  context 'when remove thread api is called' do
    it 'should return success status code with response for ms_teams' do
      url = "#{SERVICE_BOT_CONFIG[:freshconnect][:host]}/api/collab/v1/threads/12345"
      stub_request(:delete, url).to_return(body: REMOVE_THREAD_SUCCESS_RESPONSE.to_json, status: 202, headers: { content_type: 'application/json' })
      response = ServiceBot::Collaboration::RemoveThread.new(REMOVE_THREAD_PARAMS_MS_TEAMS.merge({context_id: @ticket.display_id})).call
      expect(response.status).to eq(202)
      expect(response.body).to eq(REMOVE_THREAD_SUCCESS_RESPONSE)
    end

    it 'should return success status code with response for slack' do
      url = "#{SERVICE_BOT_CONFIG[:freshconnect][:host]}/api/collab/v1/threads/54321"
      stub_request(:delete, url).to_return(body: REMOVE_THREAD_SUCCESS_RESPONSE.to_json, status: 202, headers: { content_type: 'application/json' })
      response = ServiceBot::Collaboration::RemoveThread.new(REMOVE_THREAD_PARAMS_SLACK.merge({context_id: @ticket.display_id})).call
      expect(response.status).to eq(202)
      expect(response.body).to eq(REMOVE_THREAD_SUCCESS_RESPONSE)
    end

    it 'should return error response for ms_teams' do
      url = "#{SERVICE_BOT_CONFIG[:freshconnect][:host]}/api/collab/v1/threads/12345"
      stub_request(:delete, url).to_return(body: REMOVE_THREAD_ERROR_RESPONSE.to_json, status: 500, headers: { content_type: 'application/json' })
      response = ServiceBot::Collaboration::RemoveThread.new(REMOVE_THREAD_PARAMS_MS_TEAMS.merge({context_id: @ticket.display_id})).call
      expect(response.status).to eq(500)
      expect(response.body).to eq(REMOVE_THREAD_ERROR_RESPONSE)
    end

    it 'should return error response for slack' do
      url = "#{SERVICE_BOT_CONFIG[:freshconnect][:host]}/api/collab/v1/threads/54321"
      stub_request(:delete, url).to_return(body: REMOVE_THREAD_ERROR_RESPONSE.to_json, status: 500, headers: { content_type: 'application/json' })
      response = ServiceBot::Collaboration::RemoveThread.new(REMOVE_THREAD_PARAMS_SLACK.merge({context_id: @ticket.display_id})).call
      expect(response.status).to eq(500)
      expect(response.body).to eq(REMOVE_THREAD_ERROR_RESPONSE)
    end
  end
end

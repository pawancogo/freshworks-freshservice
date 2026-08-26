# frozen_string_literal: true
require 'spec_helper'
RSpec.describe ServiceBot::Slack::Collaboration::CreateGroupWithUsers do
  setup :activate_authlogic

  before { @agent.make_current }
  before_all do
    @agent.make_current
    add_multiple_test_agents
  end

  def add_multiple_test_agents
    no_of_agents = 10
    (1..no_of_agents).each do
      add_test_agent(@account)
    end
  end

  CREATE_GROUP_WITH_USERS_PARAMS = { realm_channel_name: 'my channel', tool: ServiceBot::Collaboration::Constants::SLACK_TOOL }.with_indifferent_access

  CREATE_GROUP_FAILURE_BODY = { status: 409, message: 'Resource already exists: Freshchannel api failure Status code: 409 CONFLICT, Message :INVALID_GROUP, Detail: ConversationsCreateResponse(ok=false, warning=null, error=name_taken, detail=null, needed=null, provided=null, channel=null)', error: 'Resource already exists', error_type: 'RESOURCE_ALREADY_EXISTS' }.with_indifferent_access
  CREATE_GROUP_BODY = { api_version: '1.0', data: { item: { id: '7839866231326691297' } } }.with_indifferent_access
  ADD_USERS_SUCCESS_BODY = { api_version: '1.0', data: { item: { id: '7839866231326691297', failed: [], is_bot_present: false } } }.with_indifferent_access

  context 'create group API returns status 201' do
    it 'calls the add users handler if agent_emails and agent ids are given' do
      query_url = "#{SERVICE_BOT_CONFIG[:freshconnect][:host]}/api/collab/v1/groups/7839866231326691297/users"
      stub_request(:post, ServiceBot::Collaboration::Constants::CREATE_GROUP_URL).to_return(body: CREATE_GROUP_BODY.to_json, status: 201, headers: { content_type: 'application/json' })
      stub_request(:post, query_url).to_return(body: ADD_USERS_SUCCESS_BODY.to_json, status: 200, headers: { content_type: 'application/json' })

      response = ServiceBot::Slack::Collaboration::CreateGroupWithUsers.new(CREATE_GROUP_WITH_USERS_PARAMS.merge({ agent_ids: [1, 7], agent_emails: %w[agent1@test.com agent2@test.com] })).call
      expect(response.status).to eq(200)
      expect(response.body).to eq(ADD_USERS_SUCCESS_BODY)
    end

    it 'calls the add users handler if only agent_emails is given' do
      query_url = "#{SERVICE_BOT_CONFIG[:freshconnect][:host]}/api/collab/v1/groups/7839866231326691297/users"
      stub_request(:post, ServiceBot::Collaboration::Constants::CREATE_GROUP_URL).to_return(body: CREATE_GROUP_BODY.to_json, status: 201, headers: { content_type: 'application/json' })
      stub_request(:post, query_url).to_return(body: ADD_USERS_SUCCESS_BODY.to_json, status: 200, headers: { content_type: 'application/json' })

      response = ServiceBot::Slack::Collaboration::CreateGroupWithUsers.new(CREATE_GROUP_WITH_USERS_PARAMS.merge({ agent_emails: %w[agent1@test.com agent2@test.com] })).call
      expect(response.status).to eq(200)
      expect(response.body).to eq(ADD_USERS_SUCCESS_BODY)
    end

    it 'calls the add users handler if only agent ids are given' do
      query_url = "#{SERVICE_BOT_CONFIG[:freshconnect][:host]}/api/collab/v1/groups/7839866231326691297/users"
      stub_request(:post, ServiceBot::Collaboration::Constants::CREATE_GROUP_URL).to_return(body: CREATE_GROUP_BODY.to_json, status: 201, headers: { content_type: 'application/json' })
      stub_request(:post, query_url).to_return(body: ADD_USERS_SUCCESS_BODY.to_json, status: 200, headers: { content_type: 'application/json' })

      response = ServiceBot::Slack::Collaboration::CreateGroupWithUsers.new(CREATE_GROUP_WITH_USERS_PARAMS.merge({ agent_ids: [1, 7] })).call
      expect(response.status).to eq(200)
      expect(response.body).to eq(ADD_USERS_SUCCESS_BODY)
    end

    it 'returns the response without adding users if agent ids and agent emails are not given' do
      stub_request(:post, ServiceBot::Collaboration::Constants::CREATE_GROUP_URL).to_return(body: CREATE_GROUP_BODY.to_json, status: 201, headers: { content_type: 'application/json' })

      response = ServiceBot::Slack::Collaboration::CreateGroupWithUsers.new(CREATE_GROUP_WITH_USERS_PARAMS).call
      expect(response.status).to eq(201)
      expect(response.body).to eq(CREATE_GROUP_BODY)
    end
  end

  context 'create group API returns status other than 201' do
    it 'returns the response of create group API call' do
      stub_request(:post, ServiceBot::Collaboration::Constants::CREATE_GROUP_URL).to_return(body: CREATE_GROUP_FAILURE_BODY.to_json, status: 409, headers: { content_type: 'application/json' })

      response = ServiceBot::Slack::Collaboration::CreateGroupWithUsers.new(CREATE_GROUP_WITH_USERS_PARAMS).call
      expect(response.status).to eq(409)
      expect(response.body).to eq(CREATE_GROUP_FAILURE_BODY)
    end
  end
end

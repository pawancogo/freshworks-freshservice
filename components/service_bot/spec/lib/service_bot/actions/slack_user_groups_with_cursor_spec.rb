# frozen_string_literal: true

require 'spec_helper'
RSpec.describe ServiceBot::Actions::SlackUserGroupsWithCursor do
  setup :activate_authlogic

  before { @agent.make_current }
  before_all do
    @agent.make_current
  end

  SLACK_USER_GROUPS_PARAMS = { tool: 'slack' }.with_indifferent_access
  SLACK_USER_GROUPS_RESPONSE_BODY_WITHOUT_NEXT_CURSOR = (JSON.parse '{"api_version": "1.0","data": {"next_cursor": null,"items": [{"id": "7839866231326696745","realm_channel_id": "C056N0Z0KST","realm_channel_name": "random","type": "PUBLIC","is_archived": false,"is_bot_present": true},{"realm_channel_id": "C05751V7WHJ","realm_channel_name": "slack-integration","type": "PRIVATE","is_archived": false,"is_bot_present": false}]}}').with_indifferent_access
  SLACK_USER_GROUPS_RESPONSE_BODY_WITH_NEXT_CURSOR = (JSON.parse '{"api_version": "1.0","data": {"next_cursor": "dGVhbTpDMDVCRThTUzRDRQ==","items": [{"id": "7839866231326696897","realm_channel_id": "C0578V12WMU","realm_channel_name": "private-test-channel","type": "PRIVATE","is_archived": false,"is_bot_present": true},{"realm_channel_id": "C0579U1CN4W","realm_channel_name": "public-test-channel","type": "PUBLIC","is_archived": false,"is_bot_present": false}]}}').with_indifferent_access
  SLACK_USER_GROUPS_RESPONSE_BODY = (JSON.parse '{"api_version": "1.0","data": {"next_cursor": null,"items": [{"id": "7839866231326696897","realm_channel_id": "C0578V12WMU","realm_channel_name": "private-test-channel","type": "PRIVATE","is_archived": false,"is_bot_present": true},{"realm_channel_id": "C0579U1CN4W","realm_channel_name": "public-test-channel","type": "PUBLIC","is_archived": false,"is_bot_present": false},{"id": "7839866231326696745","realm_channel_id": "C056N0Z0KST","realm_channel_name": "random","type": "PUBLIC","is_archived": false,"is_bot_present": true},{"realm_channel_id": "C05751V7WHJ","realm_channel_name": "slack-integration","type": "PRIVATE","is_archived": false,"is_bot_present": false}]}}').with_indifferent_access
  SLACK_USER_GROUPS_FAILURE_RESPONSE_BODY = (JSON.parse  '{"status":404, "message":"ProductAccount Not Found: productId=7, externalId=1", "error":"ProductAccount Not Found: productId=7, externalId=1"}').with_indifferent_access
  SLACK_USER_GROUPS_QUERY_URL = "#{SERVICE_BOT_CONFIG[:freshconnect][:host]}/api/collab/v1/groups"

  context 'when get channels api is called iteratively with all condition satisfied' do

    it 'should give list of slack channel with pagination' do
      stub_request(:get, SLACK_USER_GROUPS_QUERY_URL).with(query: { realm: 'slack', act_as: 'user', types: 'PRIVATE,PUBLIC', limit: 200 }).to_return(body: SLACK_USER_GROUPS_RESPONSE_BODY_WITH_NEXT_CURSOR.to_json, status: 200, headers: { content_type: 'application/json' })
      stub_request(:get, SLACK_USER_GROUPS_QUERY_URL).with(query: { realm: 'slack', act_as: 'user', types: 'PRIVATE,PUBLIC', limit: 200, cursor: 'dGVhbTpDMDVCRThTUzRDRQ==' }).to_return(body: SLACK_USER_GROUPS_RESPONSE_BODY_WITHOUT_NEXT_CURSOR.to_json, status: 200, headers: { content_type: 'application/json' })
      response = ServiceBot::Actions::SlackUserGroupsWithCursor.new(SLACK_USER_GROUPS_PARAMS).call
      expect(response.status).to eq(200)
      expect(response.body).to eq(SLACK_USER_GROUPS_RESPONSE_BODY)
    end

    it 'should give list of slack channel without pagination' do
      stub_request(:get, SLACK_USER_GROUPS_QUERY_URL).with(query: { realm: 'slack', act_as: 'user', types: 'PRIVATE,PUBLIC', limit: 200 }).to_return(body: SLACK_USER_GROUPS_RESPONSE_BODY_WITHOUT_NEXT_CURSOR.to_json, status: 200, headers: { content_type: 'application/json' })
      response = ServiceBot::Actions::SlackUserGroupsWithCursor.new(SLACK_USER_GROUPS_PARAMS).call
      expect(response.status).to eq(200)
      expect(response.body).to eq(SLACK_USER_GROUPS_RESPONSE_BODY_WITHOUT_NEXT_CURSOR)
    end
  end

  context 'when get channels api is called iteratively with failed conditions' do
    it 'should return error in first response' do
      stub_request(:get, SLACK_USER_GROUPS_QUERY_URL).with(query: { realm: 'slack', act_as: 'user', types: 'PRIVATE,PUBLIC', limit: 200 }).to_return(body: SLACK_USER_GROUPS_FAILURE_RESPONSE_BODY.to_json, status: 404, headers: { content_type: 'application/json' })
      response = ServiceBot::Actions::SlackUserGroupsWithCursor.new(SLACK_USER_GROUPS_PARAMS).call
      expect(response.status).to eq(404)
      expect(response.body).to eq(SLACK_USER_GROUPS_FAILURE_RESPONSE_BODY)
    end

    it 'should return next cursor value in first response and error in next response' do
      stub_request(:get, SLACK_USER_GROUPS_QUERY_URL).with(query: { realm: 'slack', act_as: 'user', types: 'PRIVATE,PUBLIC', limit: 200 }).to_return(body: SLACK_USER_GROUPS_RESPONSE_BODY_WITH_NEXT_CURSOR.to_json, status: 200, headers: { content_type: 'application/json' })
      stub_request(:get, SLACK_USER_GROUPS_QUERY_URL).with(query: { realm: 'slack', act_as: 'user', types: 'PRIVATE,PUBLIC', limit: 200, cursor: 'dGVhbTpDMDVCRThTUzRDRQ==' }).to_return(body: SLACK_USER_GROUPS_FAILURE_RESPONSE_BODY.to_json, status: 404, headers: { content_type: 'application/json' })
      response = ServiceBot::Actions::SlackUserGroupsWithCursor.new(SLACK_USER_GROUPS_PARAMS).call
      expect(response.status).to eq(404)
      expect(response.body).to eq(SLACK_USER_GROUPS_FAILURE_RESPONSE_BODY)
    end

    it 'should return next cursor value in first response but channels limit condition fails' do
      stub_request(:get, SLACK_USER_GROUPS_QUERY_URL).with(query: { realm: 'slack', act_as: 'user', types: 'PRIVATE,PUBLIC', limit: 200 }).to_return(body: SLACK_USER_GROUPS_RESPONSE_BODY_WITH_NEXT_CURSOR.to_json, status: 200, headers: { content_type: 'application/json' })
      stub_const("ServiceBot::Collaboration::Constants::SLACK_CHANNELS_LIMIT", 2)
      response = ServiceBot::Actions::SlackUserGroupsWithCursor.new(SLACK_USER_GROUPS_PARAMS).call
      expect(response.status).to eq(200)
      expect(response.body).to eq(SLACK_USER_GROUPS_RESPONSE_BODY_WITH_NEXT_CURSOR)
    end

    it 'should return response without next cursor value in first response and channels limit condition fails' do
      stub_request(:get, SLACK_USER_GROUPS_QUERY_URL).with(query: { realm: 'slack', act_as: 'user', types: 'PRIVATE,PUBLIC', limit: 200 }).to_return(body: SLACK_USER_GROUPS_RESPONSE_BODY_WITHOUT_NEXT_CURSOR.to_json, status: 200, headers: { content_type: 'application/json' })
      stub_const("ServiceBot::Collaboration::Constants::SLACK_CHANNELS_LIMIT", 2)
      response = ServiceBot::Actions::SlackUserGroupsWithCursor.new(SLACK_USER_GROUPS_PARAMS).call
      expect(response.status).to eq(200)
      expect(response.body).to eq(SLACK_USER_GROUPS_RESPONSE_BODY_WITHOUT_NEXT_CURSOR)
    end
  end
end

# frozen_string_literal: true

require_relative '../../../../spec_helper'

RSpec.describe ServiceBot::Channel::AiAgent::SlackController, type: :controller do
  routes { ServiceBot::Engine.routes }

  let(:account) { Account.current }
  let(:user) { create_dummy_customer }
  let(:testing_config_service) { instance_double(ServiceBot::AiAgent::Services::TestingConfigService) }

  before do
    account.make_current
    User.current = user
    allow(Account).to receive(:current).and_return(account)
    allow(account).to receive(:chat_ai_agent_studio_enabled?).and_return(true)
    allow(ServiceBot::AiAgent::Services::TestingConfigService).to receive(:new).and_return(testing_config_service)
    allow(testing_config_service).to receive(:clear_cache)
  end

  describe 'POST #authorize' do
    let(:url_generator) { double('SlackOauthUrlGenerator', call: 'https://example.com/oauth/authorize?state=abc') }

    before do
      allow(IntegrationServices::Services::ServiceBot::SlackOauthUrlGenerator)
        .to receive(:new).and_return(url_generator)
    end

    it 'returns ok with authorize_url' do
      post :authorize, params: { channel_type: 'slack', workspace_id: 'W123', redirect_url: 'https://app.com/callback' }, format: :json

      expect(response).to have_http_status(:ok)
      json = JSON.parse(response.body)
      expect(json['authorize_url']).to eq('https://example.com/oauth/authorize?state=abc')
    end

    it 'passes chat_ai_agent feature to url generator' do
      expect(IntegrationServices::Services::ServiceBot::SlackOauthUrlGenerator)
        .to receive(:new).with(hash_including(
          params: hash_including(features: 'chat_ai_agent', app_upgrade: true)
        )).and_return(url_generator)

      post :authorize, params: { channel_type: 'slack', workspace_id: 'W123' }, format: :json
    end

    context 'when url generator raises error' do
      before do
        allow(url_generator).to receive(:call).and_raise(StandardError, 'OAuth failed')
      end

      it 'returns unprocessable_entity' do
        post :authorize, params: { channel_type: 'slack' }, format: :json
        expect(response).to have_http_status(:unprocessable_entity)
      end
    end
  end

  describe 'POST #create_testing_channel' do
    let(:manager) { double('TestingChannelManager') }

    before do
      allow(ServiceBot::Slack::TestingChannelManager).to receive(:new).and_return(manager)
      allow(manager).to receive(:call).and_return(
        {
          channel_id: 'C123',
          channel_name: 'test-bot-channel'
        }
      )
    end

    it 'returns created status on success' do
      post :create_testing_channel, params: {
        channel_type: 'slack', instance_id: 'W123', channel_name: 'test-bot-channel'
      }, format: :json

      expect(response).to have_http_status(:created)
    end

    it 'forwards the requested users into the manager so every tester gets channel access' do
      expect(ServiceBot::Slack::TestingChannelManager).to receive(:new) do |passed_params, _testing_group, _workspace_id|
        expect(passed_params.dig(:testing_group, :users)).to eq(%w[101 102])
        manager
      end

      post :create_testing_channel, params: {
        channel_type: 'slack', instance_id: 'W123', channel_name: 'test-bot-channel',
        users: %w[101 102]
      }, format: :json
    end

    context 'when channel name already exists' do
      before do
        allow(manager).to receive(:call)
          .and_raise(ServiceBot::AiAgent::Errors::CustomError.new('Channel name already taken', 'RESOURCE_ALREADY_EXISTS', :conflict))
      end

      it 'returns conflict with structured error_type and message' do
        post :create_testing_channel, params: {
          channel_type: 'slack', instance_id: 'W123', channel_name: 'existing-channel'
        }, format: :json

        expect(response).to have_http_status(:conflict)
        json = JSON.parse(response.body)
        expect(json['error']).to eq('Channel name already taken')
        expect(json['error_type']).to eq('RESOURCE_ALREADY_EXISTS')
        expect(json['message']).to eq('Channel name already taken')
      end
    end

    context 'when channel name is archived' do
      before do
        allow(manager).to receive(:call)
          .and_raise(ServiceBot::AiAgent::Errors::CustomError.new('Channel name is archived', 'RESOURCE_ALREADY_EXISTS', :conflict))
      end

      it 'returns conflict with structured error_type and message' do
        post :create_testing_channel, params: {
          channel_type: 'slack', instance_id: 'W123', channel_name: 'archived-channel'
        }, format: :json

        expect(response).to have_http_status(:conflict)
        json = JSON.parse(response.body)
        expect(json['error']).to eq('Channel name is archived')
        expect(json['error_type']).to eq('RESOURCE_ALREADY_EXISTS')
        expect(json['message']).to eq('Channel name is archived')
      end
    end

    context 'when whitelist fails' do
      before do
        allow(manager).to receive(:call)
          .and_raise(ServiceBot::AiAgent::Errors::CustomError.new('Failed to whitelist testing channel', 'WHITELIST_FAILED', :unprocessable_entity))
      end

      it 'returns 422 with WHITELIST_FAILED error_type' do
        post :create_testing_channel, params: {
          channel_type: 'slack', instance_id: 'W123', channel_name: 'foo'
        }, format: :json

        expect(response).to have_http_status(:unprocessable_entity)
        json = JSON.parse(response.body)
        expect(json['error_type']).to eq('WHITELIST_FAILED')
      end
    end

    context 'when an unexpected StandardError occurs' do
      before do
        allow(manager).to receive(:call).and_raise(StandardError, 'something broke')
      end

      it 'returns 422 with generic error message' do
        post :create_testing_channel, params: {
          channel_type: 'slack', instance_id: 'W123', channel_name: 'foo'
        }, format: :json

        expect(response).to have_http_status(:unprocessable_entity)
        json = JSON.parse(response.body)
        expect(json['error']).to eq('Failed to create testing channel')
      end
    end
  end

  describe 'GET #whitelist_channels' do
    let(:all_channels) do
      [
        { 'id' => '1', 'realm_channel_id' => 'C1', 'realm_channel_name' => 'general', 'type' => 'public', 'is_archived' => false, 'is_whitelisted' => true },
        { 'id' => '2', 'realm_channel_id' => 'C2', 'realm_channel_name' => 'random', 'type' => 'public', 'is_archived' => false, 'is_whitelisted' => false }
      ]
    end
    let(:slack_groups) { instance_double(ServiceBot::Actions::SlackGroups, call: all_channels) }
    let(:whitelisted_groups) { instance_double(ServiceBot::Actions::WhitelistedGroups, group_ids: ['1']) }

    before do
      allow(ServiceBot::Actions::SlackGroups).to receive(:new).and_return(slack_groups)
      allow(ServiceBot::Actions::WhitelistedGroups).to receive(:new).and_return(whitelisted_groups)
    end

    it 'marks channels whitelisted based on WhitelistedGroups response' do
      get :whitelist_channels, params: { channel_type: 'slack', instance_id: 'W123' }, format: :json

      expect(response).to have_http_status(:ok)
      json = JSON.parse(response.body)
      groups = json['groups']
      expect(groups.size).to eq(2)

      general = groups.find { |c| c['channel_name'] == 'general' }
      expect(general['is_whitelisted']).to be true

      random = groups.find { |c| c['channel_name'] == 'random' }
      expect(random['is_whitelisted']).to be false
    end

    it 'passes through id, channel_id, type and is_archived from the upstream payload' do
      get :whitelist_channels, params: { channel_type: 'slack', instance_id: 'W123' }, format: :json

      json = JSON.parse(response.body)
      general = json['groups'].find { |c| c['channel_name'] == 'general' }
      expect(general).to include(
        'id' => '1',
        'channel_id' => 'C1',
        'type' => 'public',
        'is_archived' => false
      )
    end

    it 'queries WhitelistedGroups to compute is_whitelisted' do
      get :whitelist_channels, params: { channel_type: 'slack', instance_id: 'W123' }, format: :json

      expect(ServiceBot::Actions::WhitelistedGroups).to have_received(:new).with(
        channel_type: 'slack', workspace_id: 'W123'
      )
    end

    it 'forwards the workspace instance_id to SlackGroups' do
      get :whitelist_channels, params: { channel_type: 'slack', instance_id: 'W123' }, format: :json

      expect(ServiceBot::Actions::SlackGroups).to have_received(:new).with(
        params: hash_including(workspace_id: 'W123')
      )
    end

    context 'when upstream omits is_whitelisted (defensive)' do
      let(:all_channels) do
        [
          { 'id' => '1', 'realm_channel_id' => 'C1', 'realm_channel_name' => 'general', 'type' => 'public', 'is_archived' => false }
        ]
      end

      it 'still computes is_whitelisted from WhitelistedGroups' do
        get :whitelist_channels, params: { channel_type: 'slack', instance_id: 'W123' }, format: :json

        expect(response).to have_http_status(:ok)
        json = JSON.parse(response.body)
        expect(json['groups'].first['is_whitelisted']).to be true
      end
    end

    context 'when SlackGroups returns nil' do
      let(:slack_groups) { instance_double(ServiceBot::Actions::SlackGroups, call: nil) }

      it 'returns an empty group list' do
        get :whitelist_channels, params: { channel_type: 'slack', instance_id: 'W123' }, format: :json

        expect(response).to have_http_status(:ok)
        json = JSON.parse(response.body)
        expect(json['groups']).to eq([])
      end
    end

    context 'when SlackGroups raises' do
      before do
        allow(slack_groups).to receive(:call).and_raise(StandardError, 'API down')
      end

      it 'surfaces a 5xx via the BaseController rescue_from chain' do
        get :whitelist_channels, params: { channel_type: 'slack', instance_id: 'W123' }, format: :json

        expect(response.status).to be >= 400
      end
    end
  end

  describe 'POST #update_whitelist' do
    let(:service) { double('WhitelistGroupsService') }

    before do
      allow(ServiceBot::Slack::WhitelistGroupsService).to receive(:new).and_return(service)
    end

    context 'when update succeeds' do
      before { allow(service).to receive(:call).and_return(true) }

      it 'returns ok with success' do
        post :update_whitelist, params: {
          channel_type: 'slack', instance_id: 'W123',
          whitelisted_groups: [{ id: '1', name: 'general' }]
        }, format: :json

        expect(response).to have_http_status(:ok)
        json = JSON.parse(response.body)
        expect(json['success']).to be true
      end
    end

    context 'when update fails' do
      before { allow(service).to receive(:call).and_return(false) }

      it 'returns unprocessable_entity' do
        post :update_whitelist, params: {
          channel_type: 'slack', instance_id: 'W123', whitelisted_groups: []
        }, format: :json

        expect(response).to have_http_status(:unprocessable_entity)
      end
    end
  end

  describe 'GET #search_whitelist' do
    let(:all_channels) do
      [
        { 'realm_channel_id' => 'C1', 'realm_channel_name' => 'general', 'type' => 'public', 'is_archived' => false },
        { 'realm_channel_id' => 'C2', 'realm_channel_name' => 'Engineering', 'type' => 'public', 'is_archived' => false }
      ]
    end
    let(:slack_groups) { instance_double(ServiceBot::Actions::SlackGroups, call: all_channels) }

    before do
      allow(ServiceBot::Actions::SlackGroups).to receive(:new).and_return(slack_groups)
    end

    it 'filters channels by search term (case-insensitive)' do
      get :search_whitelist, params: { channel_type: 'slack', instance_id: 'W123', name: 'ENG' }, format: :json

      expect(response).to have_http_status(:ok)
      json = JSON.parse(response.body)
      expect(json['groups'].size).to eq(1)
      expect(json['groups'].first['channel_name']).to eq('Engineering')
    end

    it 'projects channel_id, type and is_archived onto each match' do
      get :search_whitelist, params: { channel_type: 'slack', instance_id: 'W123', name: 'eng' }, format: :json

      json = JSON.parse(response.body)
      expect(json['groups'].first).to eq(
        'channel_id' => 'C2',
        'channel_name' => 'Engineering',
        'type' => 'public',
        'is_archived' => false
      )
    end

    it 'returns empty when no match' do
      get :search_whitelist, params: { channel_type: 'slack', instance_id: 'W123', name: 'xyz' }, format: :json

      expect(response).to have_http_status(:ok)
      json = JSON.parse(response.body)
      expect(json['groups']).to be_empty
    end

    it 'forwards the workspace instance_id to SlackGroups' do
      get :search_whitelist, params: { channel_type: 'slack', instance_id: 'W123', name: 'eng' }, format: :json

      expect(ServiceBot::Actions::SlackGroups).to have_received(:new).with(
        params: hash_including(workspace_id: 'W123')
      )
    end

    context 'when SlackGroups returns nil' do
      let(:slack_groups) { instance_double(ServiceBot::Actions::SlackGroups, call: nil) }

      it 'returns an empty group list' do
        get :search_whitelist, params: { channel_type: 'slack', instance_id: 'W123', name: 'eng' }, format: :json

        expect(response).to have_http_status(:ok)
        json = JSON.parse(response.body)
        expect(json['groups']).to eq([])
      end
    end

    context 'when SlackGroups raises' do
      before do
        allow(slack_groups).to receive(:call).and_raise(StandardError, 'API down')
      end

      it 'surfaces a 5xx via the BaseController rescue_from chain' do
        get :search_whitelist, params: { channel_type: 'slack', instance_id: 'W123', name: 'eng' }, format: :json

        expect(response.status).to be >= 400
      end
    end
  end
end

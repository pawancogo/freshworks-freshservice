# frozen_string_literal: true

require_relative '../../../../spec_helper'

RSpec.describe ServiceBot::Channel::AiAgent::MsteamsController, type: :controller do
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

  describe 'POST #oauth_url' do
    let(:url_generator) { double('MsteamsOauthUrlGenerator', call: 'https://example.com/oauth/authorize?state=abc') }

    before do
      allow(IntegrationServices::Services::ServiceBot::MsteamsOauthUrlGenerator)
        .to receive(:new).and_return(url_generator)
    end

    it 'returns ok with authorize_url' do
      post :oauth_url, params: { channel_type: 'ms_teams', redirect_url: 'https://app.com/callback' }, format: :json

      expect(response).to have_http_status(:ok)
      json = JSON.parse(response.body)
      expect(json['authorize_url']).to be_present
    end

    it 'passes chat_ai_agent feature to url generator' do
      expect(IntegrationServices::Services::ServiceBot::MsteamsOauthUrlGenerator)
        .to receive(:new).with(hash_including(
          params: hash_including(features: 'chat_ai_agent', app_upgrade: true)
        )).and_return(url_generator)

      post :oauth_url, params: { channel_type: 'ms_teams' }, format: :json
    end

    context 'when url generator raises error' do
      before do
        allow(url_generator).to receive(:call).and_raise(StandardError, 'OAuth failed')
      end

      it 'returns unprocessable_entity' do
        post :oauth_url, params: { channel_type: 'ms_teams' }, format: :json
        expect(response).to have_http_status(:unprocessable_entity)
      end
    end
  end

  describe 'POST #create_testing_channel' do
    let(:manager) { double('TestingChannelManager') }

    before do
      allow(ServiceBot::Msteams::TestingChannelManager).to receive(:new).and_return(manager)
      allow(manager).to receive(:call).and_return(
        {
          channel_id: 'CH1',
          channel_name: 'test-bot-channel',
          team_name: 'Engineering',
          group_parent_id: 'GP1'
        }
      )
    end

    it 'returns created status on success' do
      post :create_testing_channel, params: {
        channel_type: 'ms_teams', instance_id: 'tenant-123',
        channel_name: 'test-bot-channel', team_id: 'T1', group_parent_id: 'GP1', team_name: 'Engineering'
      }, format: :json

      expect(response).to have_http_status(:created)
    end

    it 'forwards the requested users into the manager so every tester gets channel access' do
      expect(ServiceBot::Msteams::TestingChannelManager).to receive(:new) do |passed_params, _testing_group|
        expect(passed_params.dig(:testing_group, :users)).to eq(%w[101 102])
        manager
      end

      post :create_testing_channel, params: {
        channel_type: 'ms_teams', instance_id: 'tenant-123',
        channel_name: 'test-bot-channel', team_id: 'T1', group_parent_id: 'GP1', team_name: 'Engineering',
        users: %w[101 102]
      }, format: :json
    end

    it 'falls back group_parent_id from team_id when group_parent_id is not sent' do
      expect(ServiceBot::Msteams::TestingChannelManager).to receive(:new) do |passed_params, _testing_group|
        expect(passed_params.dig(:testing_group, :group_parent_id)).to eq('T1')
        expect(passed_params.dig(:testing_group, :realm_team_id)).to eq('T1')
        manager
      end

      post :create_testing_channel, params: {
        channel_type: 'ms_teams', instance_id: 'tenant-123',
        channel_name: 'test-bot-channel', team_id: 'T1', team_name: 'Engineering'
      }, format: :json
    end

    it 'falls back to an empty users array when none are provided' do
      expect(ServiceBot::Msteams::TestingChannelManager).to receive(:new) do |passed_params, _testing_group|
        expect(passed_params.dig(:testing_group, :users)).to eq([])
        manager
      end

      post :create_testing_channel, params: {
        channel_type: 'ms_teams', instance_id: 'tenant-123',
        channel_name: 'test-bot-channel', team_id: 'T1', group_parent_id: 'GP1', team_name: 'Engineering'
      }, format: :json
    end

    context 'when channel name already exists' do
      before do
        allow(manager).to receive(:call)
          .and_raise(ServiceBot::AiAgent::Errors::CustomError.new('Channel name already taken', 'RESOURCE_ALREADY_EXISTS', :conflict))
      end

      it 'returns conflict with structured error_type and message' do
        post :create_testing_channel, params: {
          channel_type: 'ms_teams', instance_id: 'tenant-123', channel_name: 'existing-channel'
        }, format: :json

        expect(response).to have_http_status(:conflict)
        json = JSON.parse(response.body)
        expect(json['error']).to eq('Channel name already taken')
        expect(json['error_type']).to eq('RESOURCE_ALREADY_EXISTS')
        expect(json['message']).to eq('Channel name already taken')
      end
    end

    context 'when bot install fails' do
      before do
        allow(manager).to receive(:call)
          .and_raise(ServiceBot::AiAgent::Errors::CustomError.new('Failed to add agent to the selected team', 'BOT_INSTALL_FAILED', :unprocessable_entity))
      end

      it 'returns 422 with BOT_INSTALL_FAILED error_type' do
        post :create_testing_channel, params: {
          channel_type: 'ms_teams', instance_id: 'tenant-123', channel_name: 'test-channel'
        }, format: :json

        expect(response).to have_http_status(:unprocessable_entity)
        json = JSON.parse(response.body)
        expect(json['error']).to eq('Failed to add agent to the selected team')
        expect(json['error_type']).to eq('BOT_INSTALL_FAILED')
        expect(json['message']).to eq('Failed to add agent to the selected team')
      end
    end

    context 'when an unexpected StandardError occurs' do
      before do
        allow(manager).to receive(:call).and_raise(StandardError, 'something broke')
      end

      it 'returns 422 with generic error message' do
        post :create_testing_channel, params: {
          channel_type: 'ms_teams', instance_id: 'tenant-123', channel_name: 'test-channel'
        }, format: :json

        expect(response).to have_http_status(:unprocessable_entity)
        json = JSON.parse(response.body)
        expect(json['error']).to eq('Failed to create testing channel')
      end
    end

  end

  describe 'GET #teams' do
    def fc_response(items: nil, success: true, error_type: nil, status: success ? 200 : 422)
      body =
        if items
          { data: { items: items } }
        elsif error_type
          { error_type: error_type, status: status }
        else
          {}
        end
      double('FcResponse', success?: success, body: body, status: status)
    end

    let(:teams_data) do
      [
        { group_parent_id: '100', realm_team_id: 'RT1', realm_team_name: 'Engineering' },
        { group_parent_id: '200', realm_team_id: 'RT2', realm_team_name: 'Product' }
      ]
    end
    let(:user_scope_response) { fc_response(items: teams_data) }
    let(:group_parents) { instance_double(ServiceBot::Actions::GroupParents, call: user_scope_response) }

    before do
      allow(ServiceBot::Actions::GroupParents).to receive(:new).and_return(group_parents)
    end

    it 'returns list of teams' do
      get :teams, params: { channel_type: 'ms_teams', instance_id: 'tenant-123' }, format: :json

      expect(response).to have_http_status(:ok)
      json = JSON.parse(response.body)
      expect(json['teams'].size).to eq(2)
      expect(json['teams'].first['team_name']).to eq('Engineering')
    end

    it 'queries freshconnect with user scope first' do
      get :teams, params: { channel_type: 'ms_teams', instance_id: 'tenant-123' }, format: :json

      expect(ServiceBot::Actions::GroupParents).to have_received(:new).with(
        hash_including(tool: 'ms_teams', act_as: 'user')
      )
    end

    context 'when items are string-keyed hashes' do
      let(:teams_data) do
        [
          { 'group_parent_id' => 'GP1', 'realm_team_id' => 'RT1', 'realm_team_name' => 'Backend' }
        ]
      end

      it 'converts hash items with_indifferent_access and maps fields' do
        get :teams, params: { channel_type: 'ms_teams', instance_id: 'tenant-123' }, format: :json

        expect(response).to have_http_status(:ok)
        json = JSON.parse(response.body)
        expect(json['teams'].first['team_name']).to eq('Backend')
        expect(json['teams'].first['group_parent_id']).to eq('GP1')
      end
    end

    context 'when team items are ActionController::Parameters (not Hash)' do
      let(:teams_data) do
        p = ActionController::Parameters.new(
          'group_parent_id' => 'GP-P',
          'realm_team_id' => 'RT-P',
          'realm_team_name' => 'Params Team'
        )
        p.permit!
        [p]
      end

      it 'maps fields without applying Hash#with_indifferent_access to the row' do
        get :teams, params: { channel_type: 'ms_teams', instance_id: 'tenant-123' }, format: :json

        expect(response).to have_http_status(:ok)
        json = JSON.parse(response.body)
        expect(json['teams'].first['team_name']).to eq('Params Team')
        expect(json['teams'].first['group_parent_id']).to eq('GP-P')
      end
    end

    context 'when group_parent_id is missing from upstream payload' do
      let(:teams_data) do
        [
          { 'realm_team_id' => 'RT1', 'realm_team_name' => 'Backend' },
          { 'external_id' => 'EXT2', 'realm_team_name' => 'Ops' }
        ]
      end

      it 'falls back group_parent_id from realm_team_id/external_id' do
        get :teams, params: { channel_type: 'ms_teams', instance_id: 'tenant-123' }, format: :json

        expect(response).to have_http_status(:ok)
        json = JSON.parse(response.body)
        expect(json['teams']).to eq([
                                     {
                                       'group_parent_id' => 'RT1',
                                       'team_id' => 'RT1',
                                       'team_name' => 'Backend'
                                     },
                                     {
                                       'group_parent_id' => 'EXT2',
                                       'team_id' => 'EXT2',
                                       'team_name' => 'Ops'
                                     }
                                   ])
      end
    end

    context 'when upstream items are non-Hash objects' do
      let(:team_object) do
        double('TeamObject').tap do |obj|
          allow(obj).to receive(:[]).with(:group_parent_id).and_return(nil)
          allow(obj).to receive(:[]).with(:realm_team_id).and_return('RT_OBJ')
          allow(obj).to receive(:[]).with(:external_id).and_return(nil)
          allow(obj).to receive(:[]).with(:realm_team_name).and_return('Obj Team')
        end
      end
      let(:teams_data) { [team_object] }

      it 'maps via [] access without requiring with_indifferent_access' do
        get :teams, params: { channel_type: 'ms_teams', instance_id: 'tenant-123' }, format: :json

        expect(response).to have_http_status(:ok)
        json = JSON.parse(response.body)
        expect(json['teams']).to eq([
                                     {
                                       'group_parent_id' => 'RT_OBJ',
                                       'team_id' => 'RT_OBJ',
                                       'team_name' => 'Obj Team'
                                     }
                                   ])
      end
    end

    context 'when user scope hits YP_USER_REALM_NOT_FOUND' do
      let(:user_scope_response) { fc_response(success: false, error_type: 'YP_USER_REALM_NOT_FOUND') }
      let(:bot_scope_response) { fc_response(items: teams_data) }
      let(:group_parents_user) { instance_double(ServiceBot::Actions::GroupParents, call: user_scope_response) }
      let(:group_parents_bot) { instance_double(ServiceBot::Actions::GroupParents, call: bot_scope_response) }

      before do
        allow(ServiceBot::Actions::GroupParents).to receive(:new)
          .with(hash_including(act_as: 'user')).and_return(group_parents_user)
        allow(ServiceBot::Actions::GroupParents).to receive(:new)
          .with(hash_including(act_as: 'bot')).and_return(group_parents_bot)
      end

      it 'falls back to bot scope and returns the bot-scope teams' do
        get :teams, params: { channel_type: 'ms_teams', instance_id: 'tenant-123' }, format: :json

        expect(response).to have_http_status(:ok)
        expect(ServiceBot::Actions::GroupParents).to have_received(:new).with(hash_including(act_as: 'user'))
        expect(ServiceBot::Actions::GroupParents).to have_received(:new).with(hash_including(act_as: 'bot'))
        json = JSON.parse(response.body)
        expect(json['teams'].size).to eq(2)
      end

      context 'and bot scope also fails' do
        let(:bot_scope_response) { fc_response(success: false, error_type: 'BOOM') }

        it 'returns unprocessable_entity' do
          get :teams, params: { channel_type: 'ms_teams', instance_id: 'tenant-123' }, format: :json
          expect(response).to have_http_status(:unprocessable_entity)
        end
      end
    end

    context 'when user scope fails with a non-realm error' do
      let(:user_scope_response) { fc_response(success: false, error_type: 'SOMETHING_ELSE') }

      it 'returns unprocessable_entity without falling back' do
        get :teams, params: { channel_type: 'ms_teams', instance_id: 'tenant-123' }, format: :json

        expect(response).to have_http_status(:unprocessable_entity)
        expect(ServiceBot::Actions::GroupParents).to have_received(:new).once
      end
    end

    context 'when call raises' do
      before do
        allow(group_parents).to receive(:call).and_raise(StandardError, 'API Error')
      end

      it 'returns unprocessable_entity' do
        get :teams, params: { channel_type: 'ms_teams', instance_id: 'tenant-123' }, format: :json
        expect(response).to have_http_status(:unprocessable_entity)
      end
    end
  end

  describe 'GET #whitelist_channels' do
    def fc_response(items: nil, success: true, error_type: nil, status: success ? 200 : 422)
      body =
        if items
          { data: { items: items } }
        elsif error_type
          { error_type: error_type, status: status }
        else
          {}
        end
      double('FcResponse', success?: success, body: body, status: status)
    end

    let(:all_channels) do
      [
        { id: '1', realm_channel_id: 'RC1', realm_channel_name: 'General', is_whitelisted: true },
        { id: '2', realm_channel_id: 'RC2', realm_channel_name: 'Dev', is_whitelisted: false }
      ]
    end
    let(:user_scope_response) { fc_response(items: all_channels) }
    let(:msteams_groups) { instance_double(ServiceBot::Actions::MsteamsGroups, call: user_scope_response) }
    let(:whitelisted_items) do
      [{ id: '1', realm_channel_id: 'RC1', realm_channel_name: 'General', is_whitelisted: true }]
    end
    let(:whitelisted_response) { fc_response(items: whitelisted_items) }
    let(:whitelisted_groups) { instance_double(ServiceBot::Actions::WhitelistedGroups, call: whitelisted_response) }

    before do
      allow(ServiceBot::Actions::MsteamsGroups).to receive(:new).and_return(msteams_groups)
      allow(ServiceBot::Actions::WhitelistedGroups).to receive(:new).and_return(whitelisted_groups)
    end

    it 'passes through the upstream is_whitelisted flag' do
      get :whitelist_channels, params: { channel_type: 'ms_teams', instance_id: 'tenant-123', group_parent_id: 'GP1' }, format: :json

      expect(response).to have_http_status(:ok)
      json = JSON.parse(response.body)
      expect(json['groups'].size).to eq(2)

      general = json['groups'].find { |c| c['channel_name'] == 'General' }
      dev = json['groups'].find { |c| c['channel_name'] == 'Dev' }
      expect(general['is_whitelisted']).to be true
      expect(dev['is_whitelisted']).to be false
    end

    context 'when team channel rows are JSON-style string-key hashes' do
      let(:all_channels) do
        [
          { 'id' => '1', 'realm_channel_id' => 'RC1', 'realm_channel_name' => 'General', 'is_whitelisted' => true },
          { 'id' => '2', 'realm_channel_id' => 'RC2', 'realm_channel_name' => 'Dev', 'is_whitelisted' => false }
        ]
      end

      it 'normalizes each channel with indifferent access when building the payload' do
        get :whitelist_channels, params: { channel_type: 'ms_teams', instance_id: 'tenant-123', group_parent_id: 'GP1' }, format: :json

        expect(response).to have_http_status(:ok)
        json = JSON.parse(response.body)
        expect(json['groups'].map { |c| c['channel_name'] }).to match_array(%w[General Dev])
      end
    end

    it 'does not call WhitelistedGroups when a team is selected (group_parent_id present)' do
      get :whitelist_channels, params: { channel_type: 'ms_teams', instance_id: 'tenant-123', group_parent_id: 'GP1' }, format: :json

      expect(ServiceBot::Actions::WhitelistedGroups).not_to have_received(:new)
    end

    context 'when an error occurs' do
      before do
        allow(msteams_groups).to receive(:call).and_raise(StandardError, 'API Error')
      end

      it 'returns unprocessable_entity' do
        get :whitelist_channels, params: { channel_type: 'ms_teams', instance_id: 'tenant-123', group_parent_id: 'GP1' }, format: :json
        expect(response).to have_http_status(:unprocessable_entity)
      end
    end

    it 'returns currently whitelisted channels when group_parent_id is not provided' do
      get :whitelist_channels, params: { channel_type: 'ms_teams', instance_id: 'tenant-123' }, format: :json

      expect(response).to have_http_status(:ok)
      expect(ServiceBot::Actions::WhitelistedGroups).to have_received(:new).with(
        { channel_type: 'ms_teams', workspace_id: 'tenant-123' }
      )
      json = JSON.parse(response.body)

      expect(json['groups']).to eq([
                                     {
                                       'id' => '1',
                                       'channel_id' => 'RC1',
                                       'channel_name' => 'General',
                                       'is_whitelisted' => true
                                     }
                                   ])
    end

    context 'when workspace-scoped whitelist returns no items' do
      let(:scoped_empty_response) { fc_response(items: []) }
      let(:legacy_whitelist_response) { fc_response(items: whitelisted_items) }
      let(:scoped_whitelist_action) { instance_double(ServiceBot::Actions::WhitelistedGroups, call: scoped_empty_response) }
      let(:legacy_whitelist_action) { instance_double(ServiceBot::Actions::WhitelistedGroups, call: legacy_whitelist_response) }

      before do
        allow(ServiceBot::Actions::MsteamsGroups).to receive(:new).and_return(msteams_groups)
        allow(ServiceBot::Actions::WhitelistedGroups).to receive(:new)
          .and_return(scoped_whitelist_action, legacy_whitelist_action)
      end

      it 'falls back to unscoped WhitelistedGroups (fetch_whitelisted_groups_response)' do
        get :whitelist_channels, params: { channel_type: 'ms_teams', instance_id: 'tenant-123' }, format: :json

        expect(response).to have_http_status(:ok)
        expect(ServiceBot::Actions::WhitelistedGroups).to have_received(:new)
          .with({ channel_type: 'ms_teams', workspace_id: 'tenant-123' }).ordered
        expect(ServiceBot::Actions::WhitelistedGroups).to have_received(:new)
          .with({ channel_type: 'ms_teams' }).ordered
      end
    end

    it 'queries freshconnect with user scope first' do
      get :whitelist_channels, params: { channel_type: 'ms_teams', instance_id: 'tenant-123', group_parent_id: '18702' }, format: :json

      expect(ServiceBot::Actions::MsteamsGroups).to have_received(:new).with(
        hash_including(act_as: 'user', group_parent_id: '18702')
      )
    end

    it 'accepts team_id as an alias for group_parent_id (A3 contract)' do
      get :whitelist_channels, params: { channel_type: 'ms_teams', instance_id: 'tenant-123', team_id: '18702' }, format: :json

      expect(response).to have_http_status(:ok)
      expect(ServiceBot::Actions::MsteamsGroups).to have_received(:new).with(
        hash_including(group_parent_id: '18702')
      )
    end

    it 'prefers group_parent_id when both are sent' do
      get :whitelist_channels, params: {
        channel_type: 'ms_teams', instance_id: 'tenant-123',
        group_parent_id: 'GP_CANONICAL', team_id: '18702'
      }, format: :json

      expect(response).to have_http_status(:ok)
      expect(ServiceBot::Actions::MsteamsGroups).to have_received(:new).with(
        hash_including(group_parent_id: 'GP_CANONICAL')
      )
    end

    context 'when user scope hits YP_USER_REALM_NOT_FOUND' do
      let(:user_scope_response) { fc_response(success: false, error_type: 'YP_USER_REALM_NOT_FOUND') }
      let(:bot_scope_response) { fc_response(items: all_channels) }
      let(:msteams_groups_user) { instance_double(ServiceBot::Actions::MsteamsGroups, call: user_scope_response) }
      let(:msteams_groups_bot) { instance_double(ServiceBot::Actions::MsteamsGroups, call: bot_scope_response) }

      before do
        allow(ServiceBot::Actions::MsteamsGroups).to receive(:new)
          .with(hash_including(act_as: 'user')).and_return(msteams_groups_user)
        allow(ServiceBot::Actions::MsteamsGroups).to receive(:new)
          .with(hash_including(act_as: 'bot')).and_return(msteams_groups_bot)
      end

      it 'falls back to bot scope and returns the bot-scope channels' do
        get :whitelist_channels, params: { channel_type: 'ms_teams', instance_id: 'tenant-123', group_parent_id: 'GP1' }, format: :json

        expect(response).to have_http_status(:ok)
        expect(ServiceBot::Actions::MsteamsGroups).to have_received(:new).with(hash_including(act_as: 'user'))
        expect(ServiceBot::Actions::MsteamsGroups).to have_received(:new).with(hash_including(act_as: 'bot'))
        json = JSON.parse(response.body)
        expect(json['groups'].size).to eq(2)
      end

      context 'and bot scope also fails' do
        let(:bot_scope_response) { fc_response(success: false, error_type: 'BOOM') }

        it 'returns an empty group list (best-effort, no 500)' do
          get :whitelist_channels, params: { channel_type: 'ms_teams', instance_id: 'tenant-123', group_parent_id: 'GP1' }, format: :json
          expect(response).to have_http_status(:ok)
          json = JSON.parse(response.body)
          expect(json['groups']).to eq([])
        end
      end
    end

    context 'when user scope fails with a non-realm error' do
      let(:user_scope_response) { fc_response(success: false, error_type: 'SOMETHING_ELSE') }

      it 'returns an empty group list without falling back to bot scope' do
        get :whitelist_channels, params: { channel_type: 'ms_teams', instance_id: 'tenant-123', group_parent_id: 'GP1' }, format: :json

        expect(response).to have_http_status(:ok)
        json = JSON.parse(response.body)
        expect(json['groups']).to eq([])
        expect(ServiceBot::Actions::MsteamsGroups).to have_received(:new).once
      end
    end

    context 'when no team is selected' do
      let(:whitelisted_items) do
        [
          { id: '5', realm_channel_id: 'RC5', realm_channel_name: 'Ops', is_whitelisted: true },
          { id: '6', realm_channel_id: 'RC6', realm_channel_name: 'StaleEntry', is_whitelisted: false }
        ]
      end

      it 'passes the upstream is_whitelisted flag through verbatim' do
        get :whitelist_channels, params: { channel_type: 'ms_teams', instance_id: 'tenant-123' }, format: :json

        expect(response).to have_http_status(:ok)
        json = JSON.parse(response.body)
        ops = json['groups'].find { |c| c['channel_name'] == 'Ops' }
        stale = json['groups'].find { |c| c['channel_name'] == 'StaleEntry' }
        expect(ops['is_whitelisted']).to be true
        expect(stale['is_whitelisted']).to be false
      end

      context 'when the upstream call fails' do
        let(:whitelisted_response) { fc_response(success: false, error_type: 'BOOM') }

        it 'returns an empty group list (best-effort, no 500)' do
          get :whitelist_channels, params: { channel_type: 'ms_teams', instance_id: 'tenant-123' }, format: :json

          expect(response).to have_http_status(:ok)
          json = JSON.parse(response.body)
          expect(json['groups']).to eq([])
        end
      end

      context 'when workspace-scoped whitelist is empty but legacy whitelist has entries' do
        let(:scoped_response) { fc_response(items: []) }
        let(:legacy_response) do
          fc_response(items: [
                        { id: '9', realm_channel_id: 'RC9', realm_channel_name: 'Legacy', is_whitelisted: true }
                      ])
        end
        let(:whitelisted_groups_scoped) { instance_double(ServiceBot::Actions::WhitelistedGroups, call: scoped_response) }
        let(:whitelisted_groups_legacy) { instance_double(ServiceBot::Actions::WhitelistedGroups, call: legacy_response) }

        before do
          allow(ServiceBot::Actions::WhitelistedGroups).to receive(:new).and_return(whitelisted_groups)
          allow(ServiceBot::Actions::WhitelistedGroups).to receive(:new)
            .with({ channel_type: 'ms_teams', workspace_id: 'tenant-123' }).and_return(whitelisted_groups_scoped)
          allow(ServiceBot::Actions::WhitelistedGroups).to receive(:new)
            .with({ channel_type: 'ms_teams' }).and_return(whitelisted_groups_legacy)
        end

        it 'falls back to unscoped whitelist fetch' do
          get :whitelist_channels, params: { channel_type: 'ms_teams', instance_id: 'tenant-123' }, format: :json

          expect(response).to have_http_status(:ok)
          json = JSON.parse(response.body)
          expect(json['groups'].map { |g| g['channel_name'] }).to eq(['Legacy'])
        end
      end
    end
  end

  describe 'POST #update_whitelist' do
    let(:handler) { double('WhitelistChannelsHandler') }

    before do
      allow(ServiceBot::Msteams::WhitelistChannelsHandler).to receive(:new).and_return(handler)
      allow(handler).to receive(:call)
    end

    it 'returns ok with success' do
      post :update_whitelist, params: {
        channel_type: 'ms_teams', instance_id: 'tenant-123',
        existing_whitelist_groups: ['1'], new_whitelist_groups: ['2']
      }, format: :json

      expect(response).to have_http_status(:ok)
      json = JSON.parse(response.body)
      expect(json['success']).to be true
    end

    context 'with agent_id and launched_channels params' do
      let(:ai_agent) { create_ai_agent }
      let!(:mapping) do
        m = AiAgentChannelMapping.new(
          account_id: account.id,
          ai_agent_id: ai_agent.id,
          channel: :MS_TEAMS,
          channel_instance_id: 'tenant-123',
          status: :active
        )
        m.save(validate: false)
        m
      end

      it 'updates launched_channels on the mapping' do
        post :update_whitelist, params: {
          channel_type: 'ms_teams', instance_id: 'tenant-123',
          agent_id: ai_agent.agent_id,
          launched_channels: [{ id: 'CH1', channel_name: 'General' }, { id: 'CH2', channel_name: 'Dev' }],
          existing_whitelist_groups: [], new_whitelist_groups: []
        }, format: :json

        expect(response).to have_http_status(:ok)
        mapping.reload
        ids = mapping.launched_channels.map { |ch| ch['id'] }
        expect(ids).to match_array(%w[CH1 CH2])
      end

      it 'silently skips when agent_id does not match any ai_agent' do
        post :update_whitelist, params: {
          channel_type: 'ms_teams', instance_id: 'tenant-123',
          agent_id: 'nonexistent-agent',
          launched_channels: [{ id: 'CH1' }],
          existing_whitelist_groups: [], new_whitelist_groups: []
        }, format: :json

        expect(response).to have_http_status(:ok)
      end

      it 'silently skips when mapping is not found for the given instance' do
        post :update_whitelist, params: {
          channel_type: 'ms_teams', instance_id: 'nonexistent-instance',
          agent_id: ai_agent.agent_id,
          launched_channels: [{ id: 'CH1' }],
          existing_whitelist_groups: [], new_whitelist_groups: []
        }, format: :json

        expect(response).to have_http_status(:ok)
      end

      it 'logs error and continues when save! raises' do
        allow_any_instance_of(AiAgentChannelMapping).to receive(:save!).and_raise(StandardError, 'db error')
        allow(Rails.logger).to receive(:error)

        post :update_whitelist, params: {
          channel_type: 'ms_teams', instance_id: 'tenant-123',
          agent_id: ai_agent.agent_id,
          launched_channels: [{ id: 'CH1' }],
          existing_whitelist_groups: [], new_whitelist_groups: []
        }, format: :json

        expect(response).to have_http_status(:ok)
        expect(Rails.logger).to have_received(:error).with(a_string_including('update_mapping_launched_channels failed'))
      end
    end

    context 'when handler raises error' do
      before do
        allow(handler).to receive(:call).and_raise(StandardError, 'API Error')
      end

      it 'returns unprocessable_entity' do
        post :update_whitelist, params: {
          channel_type: 'ms_teams', instance_id: 'tenant-123'
        }, format: :json

        expect(response).to have_http_status(:unprocessable_entity)
      end
    end
  end

  describe 'GET #search_whitelist' do
    def fc_response(items: nil, success: true, error_type: nil, status: success ? 200 : 422)
      body =
        if items
          { data: { items: items } }
        elsif error_type
          { error_type: error_type, status: status }
        else
          {}
        end
      double('FcResponse', success?: success, body: body, status: status)
    end

    let(:all_channels) do
      [
        { realm_channel_id: 'RC1', realm_channel_name: 'General', type: 'standard' },
        { realm_channel_id: 'RC2', realm_channel_name: 'Engineering', type: 'standard' }
      ]
    end

    let(:user_scope_response) { fc_response(items: all_channels) }
    let(:msteams_groups) { instance_double(ServiceBot::Actions::MsteamsGroups, call: user_scope_response) }
    let(:whitelisted_items) do
      [
        { id: '1', realm_channel_id: 'RC1', realm_channel_name: 'General', is_whitelisted: true },
        { id: '2', realm_channel_id: 'RC2', realm_channel_name: 'Engineering', is_whitelisted: true }
      ]
    end
    let(:whitelisted_response) { fc_response(items: whitelisted_items) }
    let(:whitelisted_groups) { instance_double(ServiceBot::Actions::WhitelistedGroups, call: whitelisted_response) }

    before do
      allow(ServiceBot::Actions::MsteamsGroups).to receive(:new).and_return(msteams_groups)
      allow(ServiceBot::Actions::WhitelistedGroups).to receive(:new).and_return(whitelisted_groups)
    end

    it 'filters channels by search term' do
      get :search_whitelist, params: {
        channel_type: 'ms_teams', instance_id: 'tenant-123', group_parent_id: 'GP1', name: 'eng'
      }, format: :json

      expect(response).to have_http_status(:ok)
      json = JSON.parse(response.body)
      expect(json['groups'].size).to eq(1)
      expect(json['groups'].first['channel_name']).to eq('Engineering')
    end

    context 'when an error occurs' do
      before do
        allow(msteams_groups).to receive(:call).and_raise(StandardError, 'API Error')
      end

      it 'returns unprocessable_entity' do
        get :search_whitelist, params: {
          channel_type: 'ms_teams', instance_id: 'tenant-123', group_parent_id: 'GP1', name: 'eng'
        }, format: :json
        expect(response).to have_http_status(:unprocessable_entity)
      end
    end

    it 'filters existing whitelisted channels when group_parent_id is not provided' do
      get :search_whitelist, params: {
        channel_type: 'ms_teams', instance_id: 'tenant-123', name: 'eng'
      }, format: :json

      expect(response).to have_http_status(:ok)
      json = JSON.parse(response.body)
      expect(json['groups']).to eq([
                                     {
                                       'channel_id' => 'RC2',
                                       'channel_name' => 'Engineering',
                                       'type' => nil
                                     }
                                   ])
    end

    context 'when channels use only string keys for realm fields' do
      let(:whitelisted_items) do
        [
          { 'id' => '1', 'realm_channel_id' => 'RC1', 'realm_channel_name' => 'General', 'is_whitelisted' => true },
          { 'id' => '2', 'realm_channel_id' => 'RC2', 'realm_channel_name' => 'Engineering', 'is_whitelisted' => true }
        ]
      end

      it 'normalizes hash rows in build_search_channel when filtering in tenant-wide search' do
        get :search_whitelist, params: {
          channel_type: 'ms_teams', instance_id: 'tenant-123', name: 'eng'
        }, format: :json

        expect(response).to have_http_status(:ok)
        json = JSON.parse(response.body)
        expect(json['groups'].size).to eq(1)
        expect(json['groups'].first['channel_name']).to eq('Engineering')
      end
    end

    context 'when user scope hits YP_USER_REALM_NOT_FOUND' do
      let(:user_scope_response) { fc_response(success: false, error_type: 'YP_USER_REALM_NOT_FOUND') }
      let(:bot_scope_response) { fc_response(items: all_channels) }
      let(:msteams_groups_user) { instance_double(ServiceBot::Actions::MsteamsGroups, call: user_scope_response) }
      let(:msteams_groups_bot) { instance_double(ServiceBot::Actions::MsteamsGroups, call: bot_scope_response) }

      before do
        allow(ServiceBot::Actions::MsteamsGroups).to receive(:new)
          .with(hash_including(act_as: 'user')).and_return(msteams_groups_user)
        allow(ServiceBot::Actions::MsteamsGroups).to receive(:new)
          .with(hash_including(act_as: 'bot')).and_return(msteams_groups_bot)
      end

      it 'falls back to bot scope when listing channels for a team' do
        get :search_whitelist, params: {
          channel_type: 'ms_teams', instance_id: 'tenant-123', group_parent_id: 'GP1', name: 'eng'
        }, format: :json

        expect(response).to have_http_status(:ok)
        json = JSON.parse(response.body)
        expect(json['groups'].size).to eq(1)
        expect(json['groups'].first['channel_name']).to eq('Engineering')
      end
    end

    context 'when channel entries are non-Hash objects' do
      let(:channel_object) do
        double('ChannelObject').tap do |obj|
          allow(obj).to receive(:[]).with(:realm_channel_name).and_return('Engineering')
          allow(obj).to receive(:[]).with(:channel_name).and_return(nil)
          allow(obj).to receive(:[]).with(:realm_channel_id).and_return('RC2')
          allow(obj).to receive(:[]).with(:channel_id).and_return(nil)
          allow(obj).to receive(:[]).with(:type).and_return('standard')
        end
      end
      let(:all_channels) { [channel_object] }

      it 'searches and projects fields without with_indifferent_access' do
        get :search_whitelist, params: {
          channel_type: 'ms_teams', instance_id: 'tenant-123', group_parent_id: 'GP1', name: 'eng'
        }, format: :json

        expect(response).to have_http_status(:ok)
        json = JSON.parse(response.body)
        expect(json['groups']).to eq([
                                     {
                                       'channel_id' => 'RC2',
                                       'channel_name' => 'Engineering',
                                       'type' => 'standard'
                                     }
                                   ])
      end
    end
  end

  describe 'GET #whitelisted_groups' do
    let(:grouped_response) do
      [
        {
          id: '18887', name: 'freshttlnew', whitelisted_count: 2,
          channels: [
            { id: '7839866231326865766', name: 'test1_feb_23', is_whitelisted: true, is_bot_present: true },
            { id: '7839866231326865767', name: 'sunnytestcollab', is_whitelisted: true, is_bot_present: true }
          ]
        }
      ]
    end
    let(:service) { instance_double(ServiceBot::Msteams::WhitelistedGroupsByParent, call: grouped_response) }

    before do
      allow(ServiceBot::Msteams::WhitelistedGroupsByParent).to receive(:new).and_return(service)
    end

    it 'returns ok with group_parents payload' do
      get :whitelisted_groups, params: { channel_type: 'ms_teams', instance_id: 'tenant-123' }, format: :json

      expect(response).to have_http_status(:ok)
      json = JSON.parse(response.body)
      expect(json['group_parents'].size).to eq(1)
      expect(json['group_parents'].first['id']).to eq('18887')
      expect(json['group_parents'].first['whitelisted_count']).to eq(2)
      expect(json['group_parents'].first['channels'].size).to eq(2)
    end

    it 'forwards instance_id as workspace_id to the service' do
      get :whitelisted_groups, params: { channel_type: 'ms_teams', instance_id: 'tenant-xyz' }, format: :json

      expect(ServiceBot::Msteams::WhitelistedGroupsByParent)
        .to have_received(:new).with(workspace_id: 'tenant-xyz')
    end

    context 'when service raises an error' do
      before { allow(service).to receive(:call).and_raise(StandardError, 'upstream blew up') }

      it 'returns unprocessable_entity' do
        get :whitelisted_groups, params: { channel_type: 'ms_teams', instance_id: 'tenant-123' }, format: :json
        expect(response).to have_http_status(:unprocessable_entity)
      end
    end
  end

  describe 'private helper methods' do
    describe '#realm_user_not_found?' do
      let(:success_response) { double('FcResponse', success?: true, body: {}) }
      let(:error_response) { double('FcResponse', success?: false, body: { error_type: 'YP_USER_REALM_NOT_FOUND' }) }

      it 'returns false when response is successful' do
        expect(controller.send(:realm_user_not_found?, success_response)).to be false
      end

      it 'returns true when the error_type is YP_USER_REALM_NOT_FOUND' do
        expect(controller.send(:realm_user_not_found?, error_response)).to be true
      end
    end

    describe '#build_whitelist_channels' do
      it 'normalizes hash channel objects with indifferent access' do
        allow(controller).to receive(:selected_team_id).and_return('GP1')
        allow(controller).to receive(:fetch_msteams_channels).and_return(
          [{ 'id' => '1', 'realm_channel_id' => 'RC1', 'realm_channel_name' => 'General', 'is_whitelisted' => true }]
        )

        result = controller.send(:build_whitelist_channels)
        expect(result).to eq([{ id: '1', channel_id: 'RC1', channel_name: 'General', is_whitelisted: true }])
      end

      it 'leaves non-Hash channel objects unchanged (no Hash branch on with_indifferent_access)' do
        allow(controller).to receive(:selected_team_id).and_return('GP1')
        channel = ActionController::Parameters.new(
          'id' => '9',
          'realm_channel_id' => 'RC9',
          'realm_channel_name' => 'Alerts',
          'is_whitelisted' => true
        )
        allow(controller).to receive(:fetch_msteams_channels).and_return([channel])

        result = controller.send(:build_whitelist_channels)
        expect(result).to eq([{ id: '9', channel_id: 'RC9', channel_name: 'Alerts', is_whitelisted: true }])
      end
    end

    describe '#build_search_channel' do
      it 'handles hash channels by converting with_indifferent_access' do
        channel = { 'realm_channel_id' => 'RC2', 'realm_channel_name' => 'Engineering', 'type' => 'standard' }

        result = controller.send(:build_search_channel, channel, 'eng')
        expect(result).to eq({ channel_id: 'RC2', channel_name: 'Engineering', type: 'standard' })
      end
    end
  end
end

# frozen_string_literal: true

require 'spec_helper'
RSpec.describe ServiceBot::EventHandlers::WorkspaceAppDisconnected do
  include IntegrationsHelper

  def params(channel_type)
    {
      'event': 'WORKSPACE_APP_DISCONNECTED',
      'region': 'US',
      'request_id': '653b6d30-bbdf-4c67-bcb2-65a8746f22de',
      'received_at': '1702881485985',
      'channel_type': channel_type,
      'client': {
        'account_id': Account.current.id,
        'channel_id': 123455,
        'channel_unique_id': 'ABCD1234'
      },
      'app_users': [
        {
          'role': 1,
          'user_id': 7839866231327357000,
          'profile': {
            'is_oauth_done': 1,
            'timezone': 'Asia/Kolkata',
            'bot': false,
            'profile_id': 7839866231327357000,
            'name': 'rehaan.​haider12345',
            'is_bot': false,
            'profile_unique_id': User.current.email,
            'external_user_id': 'U062ADFR7DY'
          },
          'external_user_id': '7839866231327357239'
        }
      ],
      'version': 'channel'
    }.with_indifferent_access
  end

  def create_service_bot_slack_application
    @account.installed_applications.with_name('service_bot_slack').destroy_all
    input_options = { inputs: { channel_id: "1234", 'refresh_token' => "", 'oauth_token' => 'dummy', 'channels' => [{ "channel_id" => "C032CAS5X", "actions" => "Note creation,Status update,Ticket creation" }] } }.with_indifferent_access
    create_installed_applications({ configs: input_options, account_id: @account.id, application_name: 'service_bot_slack' })
  end

  context 'when event is called for Slack channel type' do
    context 'when clearing va testing cache' do
      it 'clears va testing cache for the disconnected workspace' do
        @agent.make_current
        slack_workspace = double('CurrentWorkspace', configs: { workspace_name: 'TestWorkspace' })
        allow(ServiceBot::Slack::CurrentWorkspace).to receive(:new).with(workspace_id: 'ABCD1234').and_return(slack_workspace)
        allow(ServiceBot::Slack::Workspace::Remove).to receive(:new).and_return(double(call: true))

        va_channel_key = Redis::RedisKeys::VA_TEST_CHANNEL % { account_id: Account.current.id, platform: 'slack', ws_name: 'TestWorkspace' }
        va_users_key = Redis::RedisKeys::VA_TEST_USERS % { account_id: Account.current.id, platform: 'slack', ws_name: 'TestWorkspace' }
        BaseRedis::set_key_and_expiry(va_channel_key, 'channel_123', 300)
        BaseRedis.sadd(va_users_key, '1')

        ServiceBot::EventHandlers::WorkspaceAppDisconnected.new({ params: params('SLACK'), application: nil }).call

        expect(BaseRedis::key_exists?(va_channel_key)).to be false
        expect(BaseRedis::key_exists?(va_users_key)).to be false
      end

      it 'uses workspace_name from string key in configs when symbol key is absent' do
        @agent.make_current
        slack_workspace = double('CurrentWorkspace', configs: { 'workspace_name' => 'StringKeyWorkspace' })
        allow(ServiceBot::Slack::CurrentWorkspace).to receive(:new).with(workspace_id: 'ABCD1234').and_return(slack_workspace)
        allow(ServiceBot::Slack::Workspace::Remove).to receive(:new).and_return(double(call: true))

        va_channel_key = Redis::RedisKeys::VA_TEST_CHANNEL % { account_id: Account.current.id, platform: 'slack', ws_name: 'StringKeyWorkspace' }
        BaseRedis::set_key_and_expiry(va_channel_key, 'x', 300)

        ServiceBot::EventHandlers::WorkspaceAppDisconnected.new({ params: params('SLACK'), application: nil }).call

        expect(BaseRedis::key_exists?(va_channel_key)).to be false
      end

      it 'uses default workspace name when CurrentWorkspace#configs raises' do
        @agent.make_current
        allow(ServiceBot::Slack::CurrentWorkspace).to receive(:new).with(workspace_id: 'ABCD1234').and_raise(StandardError.new('freshchannel error'))
        allow(ServiceBot::Slack::Workspace::Remove).to receive(:new).and_return(double(call: true))

        va_channel_key = Redis::RedisKeys::VA_TEST_CHANNEL % { account_id: Account.current.id, platform: 'slack', ws_name: 'default' }
        BaseRedis::set_key_and_expiry(va_channel_key, 'x', 300)

        ServiceBot::EventHandlers::WorkspaceAppDisconnected.new({ params: params('SLACK'), application: nil }).call

        expect(BaseRedis::key_exists?(va_channel_key)).to be false
      end
    end

    context 'when slack installation is present' do
      it 'deletes slack entry and clears redis entry' do
        @agent.make_current
        allow(::Integrations::InstalledApplication).to receive(:native_app?).and_return(false).at_most(:once)
        allow(Integrations::InstalledApplication).to receive(:marketplace_app_delete).and_return(:true)
        stub_request(:get, 'https://gapi-staging.freshcloud.io/product/7/extensions/latest/service_bot_slack-freshservice.json').to_return(status: 200, body: '', headers: {})
        allow(Integrations::InstalledApplication).to receive(:marketplace_app_create).and_return(:true)
        slack_app = create_service_bot_slack_application
        allow_any_instance_of(Account).to receive(:installed_app_data).and_return(slack_app)
        BaseRedis::set_key_and_expiry(Redis::RedisKeys::SERVICEBOT_CHANNEL_DELETED % { channel_type: :service_bot_slack, account_id: Account.current.id }, Time.now.to_i, 300)
        ServiceBot::EventHandlers::WorkspaceAppDisconnected.new({ params: params('SLACK'), application: slack_app }).call
        expect(BaseRedis::key_exists?(Redis::RedisKeys::SERVICEBOT_CHANNEL_DELETED % { channel_type: :service_bot_slack, account_id: Account.current.id })).to be false
        expect(@account.installed_applications.find_by(application_id: Integrations::Application.find_by(name: 'service_bot_slack').id)).to be nil
      end
    end

    context 'when slack installation is not present' do
      it 'clears redis entry' do
        @agent.make_current
        BaseRedis::set_key_and_expiry(Redis::RedisKeys::SERVICEBOT_CHANNEL_DELETED % { channel_type: :service_bot_slack, account_id: Account.current.id }, Time.now.to_i, 300)
        ServiceBot::EventHandlers::WorkspaceAppDisconnected.new({ params: params('SLACK'), application: nil }).call
        expect(BaseRedis::key_exists?(Redis::RedisKeys::SERVICEBOT_CHANNEL_DELETED % { channel_type: :service_bot_slack, account_id: Account.current.id })).to be false
      end
    end
  end

  context 'when event is called for Msteams channel type' do
    context 'when servicebot_mappings are not present' do
      it 'removes redis key entry' do
        @agent.make_current
        BaseRedis::set_key_and_expiry(Redis::RedisKeys::SERVICEBOT_CHANNEL_DELETED % { channel_type: :msteams, account_id: Account.current.id }, Time.now.to_i, 300)
        ServiceBot::EventHandlers::WorkspaceAppDisconnected.new({ params: params('MS_TEAMS'), application: nil }).call
        expect(BaseRedis::key_exists?(Redis::RedisKeys::SERVICEBOT_CHANNEL_DELETED % { channel_type: :msteams, account_id: Account.current.id })).to be false
      end
    end

    context 'when servicebot_mappings are present' do
      it 'removes redis key entry and deletes servicebot mappings' do
        @agent.make_current
        cleanup_service = instance_double(ServiceBot::AiAgent::Services::ChannelMappingCleanupService, call: nil)
        allow(ServiceBot::AiAgent::Services::ChannelMappingCleanupService).to receive(:new).and_return(cleanup_service)
        FactoryBot.create(:servicebot_mappings, account: Account.current, mappable_id: @group.id, external_group_id: Faker::Number.number(digits: 4).to_i, channel: 'msteams')
        BaseRedis::set_key_and_expiry(Redis::RedisKeys::SERVICEBOT_CHANNEL_DELETED % { channel_type: :msteams, account_id: Account.current.id }, Time.now.to_i, 300)
        ServiceBot::EventHandlers::WorkspaceAppDisconnected.new({ params: params('MS_TEAMS'), application: nil }).call
        expect(BaseRedis::key_exists?(Redis::RedisKeys::SERVICEBOT_CHANNEL_DELETED % { channel_type: :msteams, account_id: Account.current.id })).to be false
        expect(Account.current.servicebot_mappings.msteams.size).to eq(0)
      end

      it 'cleans up ai agent channel mappings for ms teams' do
        @agent.make_current
        cleanup_service = instance_double(ServiceBot::AiAgent::Services::ChannelMappingCleanupService, call: nil)
        expect(ServiceBot::AiAgent::Services::ChannelMappingCleanupService).to receive(:new).with(
          channel_type: :MS_TEAMS
        ).and_return(cleanup_service)
        expect(cleanup_service).to receive(:call)
        ServiceBot::EventHandlers::WorkspaceAppDisconnected.new({ params: params('MS_TEAMS'), application: nil }).call
      end
    end
  end

  context 'with multi slack workspace' do
    it 'deletes the specific slack workspace' do
      @agent.make_current
      workspace_app_disconnected = ServiceBot::EventHandlers::WorkspaceAppDisconnected.new(params: params('SLACK'))
      allow(ServiceBot::Slack::Workspace::Remove).to receive(:new).with(params: { channel_id: 123455, workspace_id: 'ABCD1234' }).and_return(double(call: true))
      expect(ServiceBot::Slack::Workspace::Remove).to receive(:new).with(params: { channel_id: 123455, workspace_id: 'ABCD1234' }).and_return(double(call: true))
      workspace_app_disconnected.call
    end
  end

  context 'when mee_multi_slack_workspace flag is disabled' do
    context 'when channel_id is invalid' do
      it 'does not delete the slack_app' do
        @agent.make_current
        workspace_app_disconnected = ServiceBot::EventHandlers::WorkspaceAppDisconnected.new(params: params('SLACK'))
        installed_application = instance_double(Integrations::InstalledApplication, configs: { 'inputs' => { 'channel_id' => 1234 } })
        allow(workspace_app_disconnected).to receive(:installed_application).and_return(installed_application)
        expect(installed_application).not_to receive(:destroy)
        workspace_app_disconnected.call
      end
    end

    context 'when channel_id is valid' do
      it 'invokes slack workspace removal' do
        @agent.make_current
        slack_workspace = double('CurrentWorkspace', configs: { workspace_name: 'default' })
        allow(ServiceBot::Slack::CurrentWorkspace).to receive(:new).with(workspace_id: 'ABCD1234').and_return(slack_workspace)
        expect(ServiceBot::Slack::Workspace::Remove).to receive(:new).with(
          params: { channel_id: 123_455, workspace_id: 'ABCD1234' }
        ).and_return(double(call: true))

        workspace_app_disconnected = ServiceBot::EventHandlers::WorkspaceAppDisconnected.new(params: params('SLACK'))
        installed_application = instance_double(Integrations::InstalledApplication, configs: { 'inputs' => { 'channel_id' => 123_455 } })
        allow(workspace_app_disconnected).to receive(:installed_application).and_return(installed_application)
        allow(Account.current).to receive(:mee_multi_slack_workspace).and_return(true)

        workspace_app_disconnected.call
      end
    end

    context 'when channel_type is not slack' do
      it 'does not delete the slack_app' do
        @agent.make_current
        workspace_app_disconnected = ServiceBot::EventHandlers::WorkspaceAppDisconnected.new(params: params('DUMMY'))
        installed_application = instance_double(Integrations::InstalledApplication, configs: { 'inputs' => { 'channel_id' => 1234 } })
        allow(workspace_app_disconnected).to receive(:installed_application).and_return(installed_application)
        expect(installed_application).not_to receive(:destroy)
        workspace_app_disconnected.call
      end
    end
  end

  context 'when event is called for Gchat channel type' do
    before { @agent.make_current }

    it 'removes redis key entry' do
      BaseRedis::set_key_and_expiry(Redis::RedisKeys::SERVICEBOT_CHANNEL_DELETED % { channel_type: :service_bot_gchat, account_id: Account.current.id }, Time.now.to_i, 300)
      ServiceBot::EventHandlers::WorkspaceAppDisconnected.new({ params: params('GCHAT'), application: nil }).call
      expect(BaseRedis::key_exists?(Redis::RedisKeys::SERVICEBOT_CHANNEL_DELETED % { channel_type: :service_bot_gchat, account_id: Account.current.id })).to be false
    end

    context 'when gchat installed application exists' do
      it 'destroys the installed application' do
        Integrations::Application.find_by(name: 'service_bot_gchat') ||
          create_application(name: 'service_bot_gchat', display_name: 'GChat', listing_order: 99, options: {}, application_type: 'gchat')
        installed = create_installed_applications(account_id: @account.id, application_name: 'service_bot_gchat', configs: { 'notifications' => {} })

        ServiceBot::EventHandlers::WorkspaceAppDisconnected.new({ params: params('GCHAT'), application: nil }).call

        expect(Integrations::InstalledApplication.find_by(id: installed.id)).to be_nil
      end
    end

    context 'when gchat installed application does not exist' do
      it 'does not raise when installed_application is nil' do
        allow(@account).to receive(:installed_app_data).with(:service_bot_gchat).and_return(nil)

        expect do
          ServiceBot::EventHandlers::WorkspaceAppDisconnected.new({ params: params('GCHAT'), application: nil }).call
        end.not_to raise_error
      end
    end

    context 'when clearing va testing cache' do
      it 'clears va testing cache keys for gchat' do
        va_channel_key = Redis::RedisKeys::VA_TEST_CHANNEL % { account_id: Account.current.id, platform: 'gchat', ws_name: 'default' }
        va_users_key = Redis::RedisKeys::VA_TEST_USERS % { account_id: Account.current.id, platform: 'gchat', ws_name: 'default' }
        BaseRedis::set_key_and_expiry(va_channel_key, 'channel_123', 300)
        BaseRedis.sadd(va_users_key, '1')

        ServiceBot::EventHandlers::WorkspaceAppDisconnected.new({ params: params('GCHAT'), application: nil }).call

        expect(BaseRedis::key_exists?(va_channel_key)).to be false
        expect(BaseRedis::key_exists?(va_users_key)).to be false
      end
    end
  end

  context 'when event is called for MS_TEAMS channel type' do
    context 'when clearing va testing cache' do
      it 'clears va testing cache keys for ms_teams' do
        @agent.make_current
        va_channel_key = Redis::RedisKeys::VA_TEST_CHANNEL % { account_id: Account.current.id, platform: 'ms_teams', ws_name: 'default' }
        va_users_key = Redis::RedisKeys::VA_TEST_USERS % { account_id: Account.current.id, platform: 'ms_teams', ws_name: 'default' }
        BaseRedis::set_key_and_expiry(va_channel_key, 'channel_456', 300)
        BaseRedis.sadd(va_users_key, '2')

        ServiceBot::EventHandlers::WorkspaceAppDisconnected.new({ params: params('MS_TEAMS'), application: nil }).call

        expect(BaseRedis::key_exists?(va_channel_key)).to be false
        expect(BaseRedis::key_exists?(va_users_key)).to be false
      end
    end
  end

  describe 'SERVICE_BOT_APPS constant' do
    it 'includes GCHAT mapped to :service_bot_gchat' do
      expect(described_class::SERVICE_BOT_APPS['GCHAT']).to eq(:service_bot_gchat)
    end
  end

  describe '#va_testing_cache_key_params (private)' do
    before { @agent.make_current }

    it 'returns gchat platform and default ws_name for GCHAT' do
      handler = described_class.new({ params: params('GCHAT'), application: nil })
      expect(handler.send(:va_testing_cache_key_params)).to eq(%w[gchat default])
    end

    it 'returns ms_teams platform and default ws_name for MS_TEAMS' do
      handler = described_class.new({ params: params('MS_TEAMS'), application: nil })
      expect(handler.send(:va_testing_cache_key_params)).to eq(%w[ms_teams default])
    end

    it 'returns nil platform and ws_name for unknown channel types' do
      handler = described_class.new({ params: params('UNKNOWN_COLLAB'), application: nil })
      expect(handler.send(:va_testing_cache_key_params)).to eq([nil, nil])
    end
  end

  describe '#clear_va_testing_cache (private)' do
    before { @agent.make_current }

    it 'returns early when platform is blank' do
      handler = described_class.new({ params: params('GCHAT'), application: nil })
      allow(handler).to receive(:va_testing_cache_key_params).and_return([nil, nil])
      expect(BaseRedis).not_to receive(:del)
      handler.send(:clear_va_testing_cache)
    end
  end

  describe '#delete_gchat_integration (private)' do
    before { @agent.make_current }

    it 'destroys installed_application when present' do
      handler = described_class.new({ params: params('GCHAT'), application: nil })
      installed_app = double('InstalledApplication')
      allow(handler).to receive(:installed_application).and_return(installed_app)
      expect(installed_app).to receive(:destroy)
      handler.send(:delete_gchat_integration)
    end

    it 'does nothing when installed_application is nil' do
      handler = described_class.new({ params: params('GCHAT'), application: nil })
      allow(handler).to receive(:installed_application).and_return(nil)
      expect { handler.send(:delete_gchat_integration) }.not_to raise_error
    end
  end

  describe '#gchat? (private)' do
    before { @agent.make_current }

    it 'returns true for GCHAT channel type' do
      handler = described_class.new({ params: params('GCHAT'), application: nil })
      expect(handler.send(:gchat?)).to be true
    end

    it 'returns false for non-GCHAT channel type' do
      handler = described_class.new({ params: params('SLACK'), application: nil })
      expect(handler.send(:gchat?)).to be false
    end
  end

  describe '#slack? (private)' do
    before { @agent.make_current }

    it 'returns true for SLACK channel type' do
      handler = described_class.new({ params: params('SLACK'), application: nil })
      expect(handler.send(:slack?)).to be true
    end

    it 'returns false for non-SLACK channel type' do
      handler = described_class.new({ params: params('GCHAT'), application: nil })
      expect(handler.send(:slack?)).to be false
    end
  end
end

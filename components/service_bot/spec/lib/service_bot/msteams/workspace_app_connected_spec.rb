# frozen_string_literal: true
require 'spec_helper'
require 'rails_helper'

RSpec.describe ServiceBot::Msteams::WorkspaceAppConnected do
  include IntegrationsHelper
  setup :activate_authlogic

  def teams_callback_payload
    {
      'event': 'WORKSPACE_APP_CONNECTED',
      'region': 'US',
      'channel_type': 'MSTEAMS',
      'client' => {
        'application_id': 3,
        'account_id': 1,
        'channel_id' => 123,
        'owner_application_id': 2,
        'org_id': 11113,
        'channel_unique_id' => 'T010TRRQELV',
        'account_domain': "localhost.freshservice-dev.com",
      },
      'request_id': '8fc054e3-efb5-4213-b64d-22b44c849f90',
      'app_users': [
        {
          'user_id': 1,
          'role': 'Agent',
          'profile': {
            'profile_id': 1,
            'first_name': 'Chris',
            'last_name': 'Blesson',
            'profile_unique_id': "sample@freshservice.com",
            'external_user_id': 'String',
            'is_bot': false,
          },
        },
      ],
      'received_at': 1572525443278,
    }
  end

  before_all do
    @application = Integrations::Application.find_by(name: 'msteams')
    @agent.make_current
  end

  describe '#call' do
    context 'when channel_id is already present' do
      it 'channel_id is not updated and returns false' do
        allow_any_instance_of(Account).to receive(:installed_app_data).and_return(Integrations::InstalledApplication.new(configs: { inputs: { channel_id: '1234567' } }))
        payload = teams_callback_payload
        event = ServiceBot::Msteams::WorkspaceAppConnected.new({ params: payload })
        expect(event.call).to be false
      end
    end

    context 'when tenant_id is already present' do
      it 'tenant_id is not updated and returns false' do
        allow_any_instance_of(Account).to receive(:installed_app_data).and_return(Integrations::InstalledApplication.new(configs: { inputs: { tenant_id: 'T010TRRQELV' } }))
        payload = teams_callback_payload
        event = ServiceBot::Msteams::WorkspaceAppConnected.new({ params: payload })
        expect(event.call).to be false
      end
    end

    context 'when channel_id is not present' do
      context 'when getting email cause exception' do
        it 'returns true' do
          allow_any_instance_of(Integrations::Msteams::BotMessenger).to receive(:auth_key_to_bot).and_return(status: 200, body: '', headers: {})
          allow_any_instance_of(ServiceBot::Msteams::WorkspaceAppConnected).to receive(:email).and_raise(StandardError)
          allow_any_instance_of(ServiceBot::Msteams::WorkspaceAppConnected).to receive(:update_configs).and_return(true)
          allow_any_instance_of(ServiceBot::Msteams::WorkspaceAppConnected).to receive(:install_bot_messenger).and_return(true)
          payload = teams_callback_payload
          event = ServiceBot::Msteams::WorkspaceAppConnected.new({ params: payload })
          expect(event.call).to be true
        end
      end
    end

    describe "#hodor group channel data migration" do
      before do
        allow_any_instance_of(Account).to receive(:virtual_agent_with_esm?).and_return(true)
        allow_any_instance_of(Integrations::Msteams::BotMessenger).to receive(:push_auth_key_to_bot).and_return(:true)
        allow_any_instance_of(Account).to receive(:installed_app_data).and_return(msteams_installed_application)
        allow_any_instance_of(Integrations::InstalledApplication).to receive(:save!).and_return(true)
        Sidekiq::Worker.clear_all
      end

      context 'when msteams account is migrating from lower version and hodor data is not migrated for the account' do
        it 'enqueues job to HodorGroupChannelMigrationWorker' do
          Sidekiq::Testing.fake! do
            @account.msteams_app.configs.deep_merge!({ inputs: { channel_id: 123, 'tenant_id' => 426 } })
            BaseRedis.srem(Redis::RedisKeys::HODOR_GROUP_CHANNEL_MIGRATED_ACCOUNT_SET, @account.id)
            ServiceBot::Msteams::WorkspaceAppConnected.new(params: params_from_channel(version: '1')).call
            expect(Sidekiq::Queues.jobs_by_worker['ServiceBot::Msteams::HodorGroupChannelMigrationWorker'].size).to eq(1)
          end
        end
      end

      context 'when hodor data is already migrated for the account' do
        it 'skips enqueueing message to HodorGroupChannelMigrationWorker' do
          @account.msteams_app.configs.deep_merge!({ inputs: { channel_id: 123, 'tenant_id' => 426 } })
          BaseRedis.sadd(Redis::RedisKeys::HODOR_GROUP_CHANNEL_MIGRATED_ACCOUNT_SET, @account.id)
          ServiceBot::Msteams::WorkspaceAppConnected.new(params: params_from_channel(version: '4')).call
          expect(Sidekiq::Queues.jobs_by_worker['ServiceBot::Msteams::HodorGroupChannelMigrationWorker'].size).to eq(0)
        ensure
          BaseRedis.srem(Redis::RedisKeys::HODOR_GROUP_CHANNEL_MIGRATED_ACCOUNT_SET, @account.id)
        end
      end

      context 'when upgrading from V1 version to higher version' do
        it 'enqueues job to HodorGroupChannelMigrationWorker' do
          Sidekiq::Testing.fake! do
            @account.msteams_app.configs.deep_merge!({ inputs: { channel_id: 123, 'tenant_id' => 426, 'version': 'V1' } })
            ServiceBot::Msteams::WorkspaceAppConnected.new(params: params_from_channel(version: '5')).call
            expect(Sidekiq::Queues.jobs_by_worker['ServiceBot::Msteams::HodorGroupChannelMigrationWorker'].size).to eq(1)
          end
        end
      end

      context 'when upgrading from V2 version to higher version' do
        it 'skips enqueueing message to HodorGroupChannelMigrationWorker' do
          @account.msteams_app.configs.deep_merge!({ inputs: { channel_id: 123, 'tenant_id' => 426, 'version' => 'V2' } })
          ServiceBot::Msteams::WorkspaceAppConnected.new(params: params_from_channel(version: '5')).call
          expect(Sidekiq::Queues.jobs_by_worker['ServiceBot::Msteams::HodorGroupChannelMigrationWorker'].size).to eq(0)
        end
      end
    end

    describe '#application' do
      let(:event) { ServiceBot::Msteams::WorkspaceAppConnected.new(params: {}) }
      context 'when the application is found' do
        it 'returns the application object' do
          application_double = double('Integrations::Application')
          allow(Integrations::Application).to receive(:find_by).with(name: 'msteams').and_return(application_double)
          expect(event.send(:application)).to eq(application_double)
        end
      end
    end

    describe '#channel_configs' do
      let(:params) do
        {
          "client" => {
            "channel_id" => "123",
            "channel_unique_id" => "T010TRRQELV"
          }
        }
      end
      let(:event) { ServiceBot::Msteams::WorkspaceAppConnected.new(params: params) }

      it 'returns the correct configuration hash' do
        expected_configs = {
          inputs: {
            channel_id: 123,
            "tenant_id" => "T010TRRQELV"
          }
        }
        expect(event.send(:channel_configs)).to eq(expected_configs)
      end
    end

    before(:each) do
      allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_create).and_return(:true)
      allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_update).and_return(:true)
      allow_any_instance_of(Integrations::IntegratedResource).to receive(:marketplace_app_create).and_return(:true)
      allow_any_instance_of(Integrations::IntegratedResource).to receive(:marketplace_app_update).and_return(:true)
    end

    describe '#update_configs' do
      let(:tenant_id) { 'c12f95bc-0e41-4484-8c72-cc51098e9730' }
      let(:params) do
        { client: { channel_id: '456', channel_unique_id: tenant_id, app_version: '7' } }.with_indifferent_access
      end

      context 'when multi_msteams_tenant is enabled', account_mode: :msp do
        before do
        end
        let!(:installed_app) do
          create_installed_applications({ configs: { inputs: {} }, account_id: @account.id, application_name: 'msteams'})
        end

        context 'when integrated resource is present' do
          let!(:integrated_resource) do
            create_integrated_resource({ installed_application_id: installed_app.id, remote_integratable_id: tenant_id, local_integratable_id: 1, local_integratable_type: 'MSTEAMS', account_id: @account.id, config_data: { inputs: { msteams_setup_completed: true } } })
          end

          it 'updates integrated_resource configs' do
            allow_any_instance_of(Account).to receive(:installed_app_data).and_return(installed_app)
            event = ServiceBot::Msteams::WorkspaceAppConnected.new(params: params)
            event.send(:update_configs)
            integrated_resource.reload
            expect(integrated_resource.config_data[:inputs][:channel_id]).to eq(456)
            expect(integrated_resource.config_data[:inputs]['tenant_id']).to eq(tenant_id)
            expect(integrated_resource.config_data[:inputs]['version']).to eq('V7')
          end
        end
      end

      context 'when multi_msteams_tenant is disabled' do
        before do
        end
        let!(:installed_app) do
          create_installed_applications({ configs: { inputs: {} }, account_id: @account.id, application_name: 'msteams'})
        end

        it 'updates installed_application configs when multi tenancy mode is disabled' do
          allow_any_instance_of(Account).to receive(:installed_app_data).and_return(installed_app)
          event = ServiceBot::Msteams::WorkspaceAppConnected.new(params: params)
          event.send(:update_configs)
          installed_app.reload
          expect(installed_app.configs[:inputs]['tenant_id']).to eq(tenant_id)
          expect(installed_app.configs[:inputs][:channel_id]).to eq(456)
          expect(installed_app.configs[:inputs]['version']).to eq('V7')
        end
      end
    end

    describe '#integrated_resource' do
      let(:tenant_id) { 'c12f95bc-0e41-4484-8c72-cc51098e9730' }
      let(:params) do
        { client: { channel_id: '456', channel_unique_id: tenant_id, app_version: '7' } }.with_indifferent_access
      end

      context 'when integrated_resource exists' do
        let!(:installed_app) do
          create_installed_applications({ configs: { inputs: {} }, account_id: @account.id, application_name: 'msteams'})
        end
        let!(:integrated_resource) do
          create_integrated_resource({ installed_application_id: installed_app.id, remote_integratable_id: tenant_id, local_integratable_id: 1, local_integratable_type: 'MSTEAMS', account_id: @account.id, config_data: { inputs: { msteams_setup_completed: true } } })
        end

        it 'returns existing TenantResource' do
          allow_any_instance_of(Account).to receive(:installed_app_data).with(:msteams).and_return(installed_app)
          event = ServiceBot::Msteams::WorkspaceAppConnected.new(params: params)
          result = event.send(:integrated_resource)

          expect(result).to be_a(ServiceBot::Msteams::TenantResource)
          expect(result.remote_integratable_id).to eq(tenant_id)
        end
      end

      context 'when integrated_resource does not exist' do
        let!(:installed_app) do
          create_installed_applications({ configs: { inputs: {} }, account_id: @account.id, application_name: 'msteams'})
        end

        it 'creates a new tenant and update configs' do
          allow_any_instance_of(Account).to receive(:installed_app_data).with(:msteams).and_return(installed_app)
          tenant_add_instance = instance_double(ServiceBot::Msteams::Tenant::Add)
          expect(ServiceBot::Msteams::Tenant::Add).to receive(:new).with(params: params).and_return(tenant_add_instance)
          expect(tenant_add_instance).to receive(:call)

          event = ServiceBot::Msteams::WorkspaceAppConnected.new(params: params)
          event.send(:integrated_resource)
        end
      end
    end

    describe '#integrated_resource_exists?' do
      let(:tenant_id) { 'c12f95bc-0e41-4484-8c72-cc51098e9730' }
      let(:params) { { "client" => { "channel_unique_id" => tenant_id } } }

      context 'when integrated_resource exists for the tenant_id' do
        let!(:installed_app) do
          create_installed_applications({ configs: { inputs: {} }, account_id: @account.id, application_name: 'msteams'})
        end
        let!(:integrated_resource) do
          create_integrated_resource({ installed_application_id: installed_app.id, remote_integratable_id: tenant_id, local_integratable_id: 1, local_integratable_type: 'MSTEAMS', account_id: @account.id, config_data: { inputs: { msteams_setup_completed: true, tenant_id: tenant_id, version: 'V7', channel_id: 1234 } } })
        end

        it 'returns true' do
          allow_any_instance_of(Account).to receive(:installed_app_data).and_return(installed_app)
          event = ServiceBot::Msteams::WorkspaceAppConnected.new(params: params)
          expect(event.send(:integrated_resource_exists?)).to be true
        end
      end

      context 'when integrated_resource does not exist for the tenant_id' do
        let!(:installed_app) do
          create_installed_applications({ configs: { inputs: {} }, account_id: @account.id, application_name: 'msteams'})
        end

        it 'returns false' do
          allow_any_instance_of(Account).to receive(:installed_app_data).and_return(installed_app)
          event = ServiceBot::Msteams::WorkspaceAppConnected.new(params: params)
          expect(event.send(:integrated_resource_exists?)).to be false
        end
      end

      context 'when installed_app does not exist' do
        it 'returns false' do
          allow_any_instance_of(Account).to receive(:installed_app_data).with(:msteams).and_return(nil)
          event = ServiceBot::Msteams::WorkspaceAppConnected.new(params: params)
          expect(event.send(:integrated_resource_exists?)).to be false
        end
      end
    end

    describe '#create_workspace' do
      let(:tenant_id) { 'c12f95bc-0e41-4484-8c72-cc51098e9730' }
      let(:params) { { "client" => { "channel_unique_id" => tenant_id } } }

      it 'calls ServiceBot::Msteams::Tenant::Add to create a new workspace' do
        tenant_add_instance = instance_double(ServiceBot::Msteams::Tenant::Add)
        expect(ServiceBot::Msteams::Tenant::Add).to receive(:new).with(params: params).and_return(tenant_add_instance)
        expect(tenant_add_instance).to receive(:call)
        event = ServiceBot::Msteams::WorkspaceAppConnected.new(params: params)
        event.send(:create_workspace)
      end
    end

    private

    def params_from_channel(version: '3')
      {
        client: {
          channel_id: '123',
          channel_unique_id: 426,
          app_version: version
        }
      }.with_indifferent_access
    end

    def msteams_installed_application
      @ms_config = { inputs: { app_name: 'msteams' } }
      @installed_app_data ||= FactoryBot.build(:installed_application, application: @application, account_id: @account.id, configs: @ms_config)
    end
  end
end

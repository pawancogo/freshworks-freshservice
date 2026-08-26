# frozen_string_literal: true
require 'spec_helper'

RSpec.describe ServiceBot::MsteamsController, type: :controller do
  include IntegrationsHelper
  routes { ServiceBot::Engine.routes }
  before { setup }

  before_all do
    @account.reload
    @account.make_current
  end

  describe '#update' do
    context 'when valid' do
      it 'updates the app settings' do
        create_msteams_installation
        allow_any_instance_of(ServiceBot::Validators::MsteamsValidation).to receive(:valid?).and_return(true)
        put :update, params: { configs: { ml_suggestions: false, testing_group: {channel_name: 'test channel_name', team_name: 'test team name', users:[1, 2]}} }, format: 'json'
        response_body = JSON.parse(response.body, symbolize_names: true)
        expect(response.status).to eq(200)
        expect(response_body).to match(configs: hash_including(ml_suggestions: false))
      end

      context 'when testing config is updated' do
        let(:update_params) do
          { configs: { testing_group: { channel_name: 'test channel', team_name: 'test name', users: [6] } } }
        end
        before do
          create_msteams_installation
          allow_any_instance_of(ServiceBot::Validators::MsteamsValidation).to receive(:valid?).and_return(true)
        end
        it 'updates testing config' do
          service_instance = instance_double(ServiceBot::VaTestingConfig)
          expect(ServiceBot::VaTestingConfig).to receive(:new).with(:ms_teams, hash_including(:inputs), update_params[:configs]).and_return(service_instance)
          updated_configs = { inputs: { testing_group: { channel_name: 'test channel', team_name: 'test name', users: [6] } } }
          expect(service_instance).to receive(:call).and_return(updated_configs)
          put :update, params: update_params, format: :json
          expect(JSON.parse(response.body, symbolize_names: true)).not_to be_empty
          expect(response.status).to eq(200)
        end

        it 'does not update testing config when testing_config_in_params is false' do
          expect(ServiceBot::VaTestingConfig).not_to receive(:new)
          put :update, params: { configs: { ml_suggestion: false} }, format: :json
          expect(response.status).to eq(200)
        end

        it 'handles exception and renders request error when VaTestingConfig raises an error' do
          allow(ServiceBot::VaTestingConfig).to receive(:new).and_raise(StandardError, 'Some error')
          allow(Rails.logger).to receive(:error)
          expect(Rails.logger).to receive(:error).with(/Failed to Update Ms Teams Config :: Some error/)
          expect(controller).to receive(:render_request_error)
            .with(:va_config_update_failed, :unprocessable_entity, code: 'va_config_update_failed')
          put :update, params: update_params, format: :json
          expect(response.status).not_to eq(200)
        end
      end

      context 'when opt_for_advance_va is passed in the params' do
        it 'updates advance va configs to true when it is true' do
          create_msteams_installation
          allow_any_instance_of(Account).to receive(:mee_va_legacy_cx?).and_return(true)
          whitelisted_groups_service = instance_double(ServiceBot::Actions::WhitelistedGroups, groups: whitelisted_channels)
          allow(ServiceBot::Actions::WhitelistedGroups).to receive(:new).with({channel_type: 'ms_teams'}).and_return(whitelisted_groups_service)
          allow(whitelisted_groups_service).to receive(:groups).and_return(whitelisted_channels)
          allow(ServiceBot::Msteams::WhitelistChannelsHandler).to receive(:new).with({ params: anything }).and_return(double('ServiceBot::Msteams::WhitelistChannelsHandler', call: true))
          allow_any_instance_of(ServiceBot::Validators::MsteamsValidation).to receive(:valid?).and_return(true)
          put :update, params: { opt_for_advance_va: true }, format: 'json'
          response_body = JSON.parse(response.body, symbolize_names: true)
          expect(response.status).to eq(200)
          expect(response_body).to match(configs: hash_including( agent_updated: false, opt_for_advance_va: true, legacy_va_customer: true, ml_suggestions: true, whitelisted_groups: whitelisted_channels ))
        end

        it 'update advance va configs to false when it is false' do
          create_msteams_installation
          allow_any_instance_of(Account).to receive(:mee_va_legacy_cx?).and_return(true)
          allow(ServiceBot::Msteams::WhitelistChannelsHandler).to receive(:new).with({ params: anything }).and_return(double('ServiceBot::Msteams::WhitelistChannelsHandler', call: true))
          allow_any_instance_of(ServiceBot::Validators::MsteamsValidation).to receive(:valid?).and_return(true)
          put :update, params: { opt_for_advance_va: false }, format: 'json'
          response_body = JSON.parse(response.body, symbolize_names: true)
          expect(response.status).to eq(200)
          expect(response_body).to match(configs: hash_including( agent_updated: false, opt_for_advance_va: false, legacy_va_customer: true, ml_suggestions: true, whitelisted_groups: [] ))
        end
      end

      context 'when virtual agent is disabled for msteams' do
        it 'disables virtual agent for slack as well' do
          allow(controller).to receive(:params).and_return(ActionController::Parameters.new({}))
          slack = instance_double(Integrations::InstalledApplication, configs: { "virtual_agent": true, })
          msteams = instance_double(Integrations::InstalledApplication, configs: { inputs: { "ml_suggestions": true, } })
          allow_any_instance_of(Account).to receive(:installed_app_data).with(:service_bot_slack).and_return(slack)
          allow_any_instance_of(Account).to receive(:installed_app_data).with(:msteams).and_return(msteams)
          expect(slack).to receive(:save!)
          controller.send(:turn_off_slack_virtual_agent)
          expect(Account.current.installed_app_data(:service_bot_slack).configs['virtual_agent']).to eq(false)
        end
      end

      context 'when virtual agent is disabled for msteams and legacy flag is enabled' do
        it 'does not disables virtual agent for slack as well' do
          allow_any_instance_of(Account).to receive(:mee_va_legacy_cx?).and_return(true)
          allow(controller).to receive(:params).and_return(ActionController::Parameters.new({}))
          slack = instance_double(Integrations::InstalledApplication, configs: { "virtual_agent": true, })
          msteams = instance_double(Integrations::InstalledApplication, configs: { inputs: { "ml_suggestions": true, } })
          allow_any_instance_of(Account).to receive(:installed_app_data).with(:service_bot_slack).and_return(slack)
          allow_any_instance_of(Account).to receive(:installed_app_data).with('msteams').and_return(msteams)
          controller.send(:turn_off_slack_virtual_agent)
          expect(Account.current.installed_app_data(:service_bot_slack).configs[:virtual_agent]).to eq(true)
        end
      end

      context 'when account is in legacy mode and ml_suggestions is turned off' do
        it 'turns off ml_suggestions and va_summarized to false' do
          create_msteams_installation
          allow_any_instance_of(Account).to receive(:mee_va_legacy_cx?).and_return(true)
          allow(ServiceBot::Msteams::WhitelistChannelsHandler).to receive(:new).with({ params: anything }).and_return(double('ServiceBot::Msteams::WhitelistChannelsHandler', call: true))
          allow_any_instance_of(ServiceBot::Validators::MsteamsValidation).to receive(:valid?).and_return(true)
          put :update, params: { configs: { ml_suggestions: false } }, format: 'json'
          response_body = JSON.parse(response.body, symbolize_names: true)
          expect(response.status).to eq(200)
          expect(response_body).to match(configs: hash_including( agent_updated: false, opt_for_advance_va: false, legacy_va_customer: true, ml_suggestions: false, whitelisted_groups: [] ))
        end
      end

      context 'when account is in legacy mode and ml_suggestions is turned on' do
        it 'it should not enable gpt' do
          create_msteams_installation
          allow_any_instance_of(Account).to receive(:mee_va_legacy_cx?).and_return(true)
          allow_any_instance_of(Account).to receive(:servicebot_chatgpt?).and_return(false)
          allow(ServiceBot::Msteams::WhitelistChannelsHandler).to receive(:new).with({ params: anything }).and_return(double('ServiceBot::Msteams::WhitelistChannelsHandler', call: true))
          allow_any_instance_of(ServiceBot::Validators::MsteamsValidation).to receive(:valid?).and_return(true)
          put :update, params: { configs: { ml_suggestions: true } }, format: 'json'
          expect(response.status).to eq(200)
          expect(Account.current.servicebot_chatgpt?).to eq(false)
        end
      end

      context 'when params does not contains ml suggestion and opt_for_advance' do
        it 'it should not enable gpt' do
          create_msteams_installation
          allow_any_instance_of(Account).to receive(:mee_va_legacy_cx?).and_return(false)
          allow_any_instance_of(Account).to receive(:servicebot_chatgpt?).and_return(false)
          allow(ServiceBot::Msteams::WhitelistChannelsHandler).to receive(:new).with({ params: anything }).and_return(double('ServiceBot::Msteams::WhitelistChannelsHandler', call: true))
          allow_any_instance_of(ServiceBot::Validators::MsteamsValidation).to receive(:valid?).and_return(true)
          put :update, params: { configs: {} }, format: 'json'
          expect(response.status).to eq(200)
          expect(Account.current.servicebot_chatgpt?).to eq(false)
        end
      end
    end

    context 'when invalid' do
      it 'renders error' do
        create_msteams_installation
        allow_any_instance_of(ServiceBot::Validators::MsteamsValidation).to receive(:valid?).and_return(false)
        put :update, params: { configs: { ml_suggestions: true } }, format: 'json'
        expect(response.status).to eq(500)
      end
    end
  end

  describe '#show' do
    context 'when msteams app is installed' do
      it 'renders features and installation info' do
        create_msteams_installation
        get :show, format: 'json'
        response_body = JSON.parse(response.body, symbolize_names: true)
        expect(response.status).to eq(200)
        expect(response_body).to have_key(:auth_required)
      end
    end
    context 'when msteams app is not installed' do
      it 'renders only installation info' do
        allow_any_instance_of(Account).to receive(:installed_app_data).and_return(nil)
        get :show, format: 'json'
        response_body = JSON.parse(response.body, symbolize_names: true)
        expect(response.status).to eq(200)
        expect(response_body).not_to have_key(:auth_required)
      end
    end
  end

  describe '#check_if_msp_client', account_mode: :msp do
    before(:each) do
      allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_create).and_return(:true)
      allow_any_instance_of(Integrations::IntegratedResource).to receive(:marketplace_app_create).and_return(:true)
    end

    context 'when workspace_id is set to MSP_CLIENT_DISPLAY_ID (3)' do
      let(:tenant_id) { 'c12f95bc-0e41-4484-8c72-cc51098e9730' }
      let!(:installed_app) do
        create_installed_applications({ configs: { inputs: {} }, account_id: @account.id, application_name: 'msteams'})
      end
      let!(:integrated_resource) do
        create_integrated_resource({ installed_application_id: installed_app.id, remote_integratable_id: tenant_id, local_integratable_id: 1, local_integratable_type: 'MSTEAMS', account_id: @account.id, config_data: { inputs: { msteams_setup_completed: true, tenant_id: tenant_id, version: 'V7', channel_id: 1234 } } })
      end

      before do
      end

      it 'grants access and returns HTTP 200' do
        get :show, params: { workspace_id: Client::MSP_CLIENT_DISPLAY_ID }, format: :json
        expect(response).to have_http_status(:ok)
      end

      it 'returns channel unique id attribute in show response' do
        get :show, params: { workspace_id: Client::MSP_CLIENT_DISPLAY_ID }, format: :json
        expect(parsed_response['id']).to eq(tenant_id)
      end
    end

    context 'when workspace_id is set to GLOBAL_WORKSPACE_DISPLAY_ID (1)' do
      it 'denies access and returns HTTP 403' do
        get :show, params: { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID }, format: :json
        expect(response).to have_http_status(:forbidden)
      end
    end

    context 'when workspace_id parameter is missing' do
      it 'denies access and returns HTTP 403' do
        get :show, params: {}, format: :json
        expect(response).to have_http_status(:forbidden)
      end
    end
  end

  def create_msteams_installation(agent_updated: false)
    user1 = create_dummy_customer
    allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_create).and_return(true)
    allow_any_instance_of(Integrations::Msteams::BotMessenger).to receive(:push_auth_key_to_bot).and_return(true)
    @account.installed_applications.with_name('msteams').destroy_all
    input_options = {
      inputs: {
        'app_name' => 'msteams',
        'tenant_id' => 'abe92291-f109-4e88-9d54-2259bb87bd6c',
        :channel_id => 7_839_866_231_326_600_314,
        'version' => 'V2',
        'ml_suggestions' => true,
        'agent_updated' => agent_updated,
        'testing_mode' => true,
        'testing_group' => {
          'channel_name' => 'test channel',
          'team_name' => 'test team',
          'channel_id' => 123,
          'team_id' => 456,
          'users' => [user1.id]
        }
      }
    }
    create_installed_applications(
      { configs: input_options, account_id: @account.id, application_name: 'msteams' }
    )
  end

  def whitelisted_channels
    [
      {
        'id': '7839866231326810520',
        'channel_id': '19:02233dc5c2394abfac34f6271ab312c1@thread.tacv2',
        'channel_name': 'General'
      },
      {
        'id': '7839866231326810525',
        'channel_id': '19:fab3f2f237cf4cf28c852e5b32161802@thread.tacv2',
        'channel_name': 'Design'
      }
    ]
  end
end

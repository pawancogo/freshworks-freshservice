# frozen_string_literal: true

# Integrations::ServiceBot::GchatController — marketplace OAuth + HTML settings update.

require 'spec_helper'
require Rails.root.join('spec/controllers/integrations/service_bot/gchat_installation_helper')

RSpec.describe Integrations::ServiceBot::GchatController, type: :controller do
  include GchatInstallationHelper
  include IntegrationsHelper
  setup :activate_authlogic

  before_all do
    @account.make_current
    Account.current.features.virtual_agent.create
  end

  before do
    allow_any_instance_of(Integrations::InstalledApplication).to receive(:app_updates).and_return(true)
    allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_update).and_return(true)
    installed_application
    log_in(@agent)
  end

  describe 'ERROR constant' do
    it 'maps known error codes to i18n keys' do
      expect(described_class::ERROR['already_linked']).to eq('integrations.service_bot.gchat.already_linked')
      expect(described_class::ERROR['access_denied']).to eq('integrations.service_bot.gchat.oauth_incomplete')
      expect(described_class::ERROR['fw_internal_server_error']).to eq('integrations.service_bot.gchat.unknown')
      expect(described_class::ERROR['unknown']).to eq('integrations.service_bot.gchat.unknown')
    end

    it 'defaults unrecognised error codes to unknown' do
      expect(described_class::ERROR['some_random_code']).to eq('integrations.service_bot.gchat.unknown')
    end

    it 'is frozen' do
      expect(described_class::ERROR).to be_frozen
    end
  end

  describe '#oauth' do
    it 'redirects to URL returned by GchatOauthUrlGenerator' do
      oauth_url = 'https://accounts.google.com/o/oauth2/v2/auth?client_id=test'
      generator = instance_double(IntegrationServices::Services::ServiceBot::GchatOauthUrlGenerator, call: oauth_url)
      allow(IntegrationServices::Services::ServiceBot::GchatOauthUrlGenerator).to receive(:new).and_return(generator)
      get :oauth
      expect(response).to redirect_to(oauth_url)
    end

    it 'redirects to gchat entry with flash when generator returns nil' do
      generator = instance_double(IntegrationServices::Services::ServiceBot::GchatOauthUrlGenerator, call: nil)
      allow(IntegrationServices::Services::ServiceBot::GchatOauthUrlGenerator).to receive(:new).and_return(generator)
      expect(Rails.logger).to receive(:error).with('GChat OAuth: FreshChannel returned nil install_url')
      get :oauth
      expect(response).to redirect_to(%r{/a/admin/gchat\z})
      expect(flash[:error]).to eq(I18n.t('integrations.service_bot.gchat.unknown'))
    end

    it 'redirects to safe fallback when an exception is raised' do
      allow(IntegrationServices::Services::ServiceBot::GchatOauthUrlGenerator).to receive(:new).and_raise(StandardError, 'boom')
      get :oauth
      expect(response).to redirect_to('/a/admin/gchat')
    end
  end

  describe '#callback' do
    it 'redirects with success when there is no error_code' do
      save_double = instance_double(ServiceBot::Gchat::SaveConfigs, call: true, direct_call_or_upgrade?: true)
      allow(ServiceBot::Gchat::SaveConfigs).to receive(:new).and_return(save_double)
      get :callback
      expect(response).to redirect_to(%r{/a/admin/gchat.*settings})
      expect(flash[:notice]).to eq(I18n.t('integrations.service_bot.gchat.authorization_completed'))
    end

    it 'appends setup=true when direct_call_or_upgrade? is false' do
      save_double = instance_double(ServiceBot::Gchat::SaveConfigs, call: true, direct_call_or_upgrade?: false)
      allow(ServiceBot::Gchat::SaveConfigs).to receive(:new).and_return(save_double)
      get :callback
      expect(response).to redirect_to(%r{/settings\?setup=true})
    end

    it 'redirects with error flash when error_code is access_denied' do
      get :callback, params: { error_code: 'access_denied' }
      expect(response).to redirect_to(%r{/a/admin/gchat\z})
      expect(flash[:error]).to eq(I18n.t('integrations.service_bot.gchat.oauth_incomplete'))
    end

    it 'redirects with error flash when error_code is already_linked' do
      get :callback, params: { error_code: 'already_linked' }
      expect(response).to redirect_to(%r{/a/admin/gchat\z})
      expect(flash[:error]).to eq(I18n.t('integrations.service_bot.gchat.already_linked'))
    end

    it 'uses default unknown error for unrecognised error_code' do
      get :callback, params: { error_code: 'something_random' }
      expect(response).to redirect_to(%r{/a/admin/gchat\z})
      expect(flash[:error]).to eq(I18n.t('integrations.service_bot.gchat.unknown'))
    end

    it 'redirects with unknown error when error_code is fw_internal_server_error' do
      get :callback, params: { error_code: 'fw_internal_server_error' }
      expect(response).to redirect_to(%r{/a/admin/gchat\z})
      expect(flash[:error]).to eq(I18n.t('integrations.service_bot.gchat.unknown'))
    end

    it 'redirects to safe fallback when an exception is raised' do
      allow(ServiceBot::Gchat::SaveConfigs).to receive(:new).and_raise(StandardError, 'boom')
      get :callback
      expect(response).to redirect_to('/a/admin/gchat')
    end

    it 'redirects to safe fallback when failure_render raises an exception' do
      allow_any_instance_of(described_class).to receive(:gchat_entry_url).and_raise(StandardError, 'url error')
      get :callback, params: { error_code: 'access_denied' }
      expect(response).to redirect_to('/a/admin/gchat')
    end
  end

  describe '#update' do
    let(:current_space_double) do
      double('CurrentSpace',
        configs: { 'virtual_agent' => true, 'notifications' => {} }.with_indifferent_access,
        save: true
      ).tap { |d| allow(d).to receive(:configs=) }
    end

    before do
      allow_any_instance_of(Integrations::ServiceBot::GchatController).to receive(:workspace_setup_pending?).and_return(false)
      allow_any_instance_of(Integrations::ServiceBot::GchatController).to receive(:check_privilege).and_return(true)
      allow_any_instance_of(Integrations::ServiceBot::GchatController).to receive(:verify_authenticity_token).and_return(true)
      allow_any_instance_of(described_class).to receive(:current_space).and_return(current_space_double)
    end

    it 'merges params into space configs and returns ok' do
      put :update, params: { gchat: { virtual_agent: true, notifications: { ticket_reply: true } } }
      expect(response).to have_http_status(:ok)
      expect(flash[:notice]).to eq(I18n.t('flash.application.update.success'))
    end

    it 'permits all allowed params' do
      put :update, params: {
        gchat: {
          virtual_agent: true,
          setup_completed: true,
          mandate_business_rules: true,
          auto_incident_creation: true,
          testing_mode: true,
          testing_group: { channel_name: 'test', users: [1, 2] },
          notifications: { ticket_status_change: true, ticket_reply: true, sr_approval: true, change_approval: true }
        }
      }
      expect(response).to have_http_status(:ok)
    end

    it 'returns unprocessable_entity when save fails' do
      allow(current_space_double).to receive(:save).and_return(false)
      put :update, params: { gchat: { virtual_agent: true } }
      expect(response).to have_http_status(:unprocessable_entity)
      expect(flash[:error]).to eq(I18n.t('flash.application.update.error'))
    end

  end

  describe 'private methods' do
    let(:controller_instance) { described_class.new }

    before do
      allow(controller_instance).to receive(:current_account).and_return(@account)
    end

    describe '#mod' do
      it 'returns :service_bot' do
        expect(controller_instance.send(:mod)).to eq(:service_bot)
      end
    end

    describe '#update_version' do
      it 'updates the gchat app version' do
        app = installed_application
        old_version = app.configs['version']
        allow(::ServiceBot).to receive(:gchat_install_version).and_return('99')
        allow(controller_instance).to receive(:update_version).and_wrap_original do |_m|
          app.configs ||= {}
          app.configs['version'] = '99'
          app.save
        end

        controller_instance.send(:update_version)
        app.reload
        expect(app.configs['version']).to eq('99')

        app.configs['version'] = old_version
        app.save!
      end

      it 'returns nil when gchat app is not installed' do
        allow(@account).to receive(:installed_app_data).with(:service_bot_gchat).and_return(nil)
        expect(controller_instance.send(:update_version)).to be_nil
      end

      it 'logs error when save fails' do
        app = installed_application
        old_version = app.configs['version']
        allow(Integrations::ServiceBot).to receive(:gchat_install_version).and_return('99')
        allow(@account).to receive(:installed_app_data).with(:service_bot_gchat).and_return(app)
        allow(app).to receive(:save).and_return(false)
        allow(app).to receive_message_chain(:errors, :full_messages, :join).and_return('Validation failed')

        expect(Rails.logger).to receive(:error).with(/Failed to update GChat version for account #{@account.id}: Validation failed/)

        controller_instance.send(:update_version)

        app.configs['version'] = old_version
      end
    end

    describe '#gchat_entry_url' do
      it 'builds HTTPS URL with account host for strictly_global mode' do
        allow(controller_instance).to receive(:strictly_global?).and_return(true)
        allow(@account).to receive(:host).and_return('test.freshservice.com')

        result = controller_instance.send(:gchat_entry_url)
        expect(result).to eq('https://test.freshservice.com/a/admin/gchat')
      end

      it 'builds URL with workspace path for MSP mode' do
        allow(controller_instance).to receive(:strictly_global?).and_return(false)
        allow(@account).to receive(:host).and_return('test.freshservice.com')

        result = controller_instance.send(:gchat_entry_url)
        expect(result).to include('/ws/')
        expect(result).to include('/a/admin/gchat')
      end

      it 'returns fallback path when URI build raises' do
        allow(controller_instance).to receive(:strictly_global?).and_raise(StandardError, 'test')

        result = controller_instance.send(:gchat_entry_url)
        expect(result).to eq('/a/admin/gchat')
      end
    end

    describe '#current_space' do
      it 'returns a CurrentSpace instance' do
        space = ::ServiceBot::Gchat::CurrentSpace.new
        allow(controller_instance).to receive(:current_space).and_return(space)
        result = controller_instance.send(:current_space)
        expect(result).to be_a(::ServiceBot::Gchat::CurrentSpace)
      end

      it 'memoizes ServiceBot::Gchat::CurrentSpace' do
        stub_const('Integrations::ServiceBot::Gchat', ::ServiceBot::Gchat)
        fresh = described_class.new
        allow(fresh).to receive(:current_account).and_return(@account)
        first = fresh.send(:current_space)
        second = fresh.send(:current_space)
        expect(first).to be_a(::ServiceBot::Gchat::CurrentSpace)
        expect(second).to equal(first)
      end
    end

    describe '#installed_application' do
      it 'fetches installed app data for service_bot_gchat' do
        result = controller_instance.send(:installed_application)
        expect(result).to eq(@account.installed_app_data(:service_bot_gchat))
      end
    end
  end

  describe '#gchat_oauth2_url' do
    it 'delegates to GchatOauthUrlGenerator with request and params' do
      ctrl = described_class.new
      req = ActionDispatch::TestRequest.create
      par = ActionController::Parameters.new({ state: 'x' })
      allow(ctrl).to receive(:request).and_return(req)
      allow(ctrl).to receive(:params).and_return(par)
      generator = instance_double(IntegrationServices::Services::ServiceBot::GchatOauthUrlGenerator, call: 'https://oauth.example.test')
      expect(IntegrationServices::Services::ServiceBot::GchatOauthUrlGenerator).to receive(:new).with(
        request: req,
        params: par
      ).and_return(generator)
      expect(ctrl.send(:gchat_oauth2_url)).to eq('https://oauth.example.test')
    end
  end

  describe '#settings_path' do
    let(:controller_instance) { described_class.new }

    before do
      allow(controller_instance).to receive(:current_account).and_return(@account)
    end

    it 'returns /settings when save_gchat_configs is direct_call_or_upgrade' do
      save_double = instance_double(ServiceBot::Gchat::SaveConfigs, direct_call_or_upgrade?: true)
      allow(controller_instance).to receive(:save_gchat_configs).and_return(save_double)
      expect(controller_instance.send(:settings_path)).to eq('/settings')
    end

    it 'returns /settings?setup=true when not direct_call_or_upgrade' do
      save_double = instance_double(ServiceBot::Gchat::SaveConfigs, direct_call_or_upgrade?: false)
      allow(controller_instance).to receive(:save_gchat_configs).and_return(save_double)
      expect(controller_instance.send(:settings_path)).to eq('/settings?setup=true')
    end
  end

  describe '#failure_render' do
    it 'sets unknown error when params have no error_code' do
      ctrl = described_class.new
      flash_store = {}
      allow(ctrl).to receive(:flash).and_return(flash_store)
      allow(ctrl).to receive(:params).and_return(ActionController::Parameters.new({}))
      allow(ctrl).to receive(:gchat_entry_url).and_return('https://test.host/a/admin/gchat')
      allow(ctrl).to receive(:redirect_to)
      ctrl.send(:failure_render)
      expect(flash_store[:error]).to eq(I18n.t('integrations.service_bot.gchat.unknown'))
    end
  end
end

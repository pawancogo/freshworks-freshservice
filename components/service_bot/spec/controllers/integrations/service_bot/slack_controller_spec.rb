# frozen_string_literal: true

require 'spec_helper'
require(Rails.root.join('spec/controllers/integrations/service_bot/slack_installation_helper'))

describe Integrations::ServiceBot::SlackController do
  include SlackInstallationHelper
  include IntegrationsHelper
  setup :activate_authlogic

  before_all do
    @account.make_current
    stub_request(:get, 'https://gapi-staging.freshcloud.io/product/7/extensions/latest/service_bot_slack-freshservice.json').to_return(status: 200, body: '', headers: {})
    Account.current.features.virtual_agent.create
  end

  before(:each) do
    # Mock app_updates to always return true so marketplace callback doesn't fail
    allow_any_instance_of(Integrations::InstalledApplication).to receive(:app_updates).and_return(true)
    
    installed_application.save
    log_in(@agent)
  end

  describe '#oauth' do
    it 'redirects to auth url with document write scope' do
      slack_oauth2_url = "https://slack.com/oauth/v2/authorize?scope=#{SERVICE_BOT_CONFIG[:slack][:scope_v3]}&client_id=1027875830709.1415451201542&state="
      get :oauth
      response.should redirect_to slack_oauth2_url
    end

    it 'redirects to auth url with document write scope' do
      slack_oauth2_url = "https://slack.com/oauth/v2/authorize?scope=#{SERVICE_BOT_CONFIG[:slack][:scope_v3]}&client_id=1027875830709.1415451201542&state="
      get :oauth
      response.should redirect_to slack_oauth2_url
    end

    it 'redirects to url which is sent from params' do
      params = { redirect_url: 'https://slack.com/oauth/v2/authorize' }
      slack_oauth2_url = "https://slack.com/oauth/v2/authorize?scope=#{SERVICE_BOT_CONFIG[:slack][:scope_v3]}&client_id=1027875830709.1415451201542&state="
      get :oauth, controller_params(params)
      response.should redirect_to slack_oauth2_url
    end

    it 'redirects to auth url when service  bot onboarding flag is enabled' do
      slack_oauth2_url = "https://slack.com/oauth/v2/authorize?scope=#{SERVICE_BOT_CONFIG[:slack][:scope_v3]}&client_id=1027875830709.1415451201542&state="
      get :oauth
      response.should redirect_to slack_oauth2_url
    end

    it 'redirects to auth url when freshid_org_v2_enabled? @account.virtual_agent_with_esm? flag are enabled' do
      allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
      allow_any_instance_of(Account).to receive(:virtual_agent_with_esm?).and_return(true)
      slack_oauth2_url = "https://slack.com/oauth/v2/authorize?scope=#{SERVICE_BOT_CONFIG[:slack][:scope_v3]}&client_id=1027875830709.1415451201542&state="
      get :oauth
      response.should redirect_to slack_oauth2_url
    end

    it 'redirects to auth url when freshid_org_v2_enabled? @account.virtual_agent_with_esm? flag are disabled enabled' do
      allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(false)
      allow_any_instance_of(Account).to receive(:virtual_agent_with_esm?).and_return(false)
      slack_oauth2_url = "https://slack.com/oauth/v2/authorize?scope=#{SERVICE_BOT_CONFIG[:slack][:scope_v3]}&client_id=1027875830709.1415451201542&state="
      get :oauth
      response.should redirect_to slack_oauth2_url
    end

    it 'redirects to auth url when freshid_org_v2_enabled? is enabled @account.virtual_agent_with_esm? flag is disabled enabled' do
      allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
      allow_any_instance_of(Account).to receive(:virtual_agent_with_esm?).and_return(false)
      slack_oauth2_url = "https://slack.com/oauth/v2/authorize?scope=#{SERVICE_BOT_CONFIG[:slack][:scope_v3]}&client_id=1027875830709.1415451201542&state="
      get :oauth
      response.should redirect_to slack_oauth2_url
    end

    it 'redirects to auth url when freshid_org_v2_enabled? is disabled @account.virtual_agent_with_esm? flag is enabled enabled' do
      allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(false)
      allow_any_instance_of(Account).to receive(:virtual_agent_with_esm?).and_return(true)
      slack_oauth2_url = "https://slack.com/oauth/v2/authorize?scope=#{SERVICE_BOT_CONFIG[:slack][:scope_v3]}&client_id=1027875830709.1415451201542&state="
      get :oauth
      response.should redirect_to slack_oauth2_url
    end
  end

  describe '#callback' do
    it 'update the workspace version' do
      allow(Account).to receive(:current).and_return(@account)
      workspace_resource = double('Integrations::IntegratedResource', configs: {version: '3'})
      allow(ServiceBot::Slack::CurrentWorkspace).to receive(:new).with(workspace_id: 'ABCD1234').and_return(workspace_resource)
      allow(workspace_resource).to receive(:save!)
      allow(workspace_resource).to receive(:configs=)
      put :callback, params: {channel_unique_id: 'ABCD1234'}
      expect(response).to redirect_to("https://#{Account.current.host}/a/admin/slack/settings?workspace_id=ABCD1234")
    end

    context 'when esm is enabled' do
      it 'should render success message when esm is enabled' do
        # stub
        allow(Account).to receive(:current).and_return(@account)
        allow(Account.current).to receive(:slack_app).and_return(installed_application)
        allow_any_instance_of(Account).to receive(:virtual_agent_with_esm?).and_return(true)
        # stub
        put :callback, params: {}
        expect(response).to redirect_to("https://#{Account.current.host}/a/admin/slack/settings")
      end

      it 'should redirect_to the url from the params' do
        # stub
        allow(Account).to receive(:current).and_return(@account)
        allow(Account.current).to receive(:slack_app).and_return(installed_application)
        allow_any_instance_of(Account).to receive(:virtual_agent_with_esm?).and_return(true)
        # stub
        virtual_agent_setup_url = "https://#{Account.current.host}/a/admin/slack/settings"
        put :callback, params: {redirect_url: virtual_agent_setup_url}
        expect(response).to redirect_to virtual_agent_setup_url
      end

      it 'should render success message when servicebot slack onboarding is enabled and app_upgrade is true' do
        # stub
        allow(Account).to receive(:current).and_return(@account)
        allow(Account.current).to receive(:slack_app).and_return(installed_application)
        allow(ServiceBot::Slack::SaveConfigs).to receive(:app_upgrade?).and_return(true)
        allow(ServiceBot::Slack::SaveConfigs).to receive(:update_version).and_return(true)
        virtual_agent_setup_url = "https://#{Account.current.host}/a/admin/slack/settings"

        # stub

        put :callback, params: {}
        expect(response).to redirect_to virtual_agent_setup_url
      end

      it 'should render success message when servicebot slack onboarding is enabled and app_upgrade is false' do
        # stub
        allow(Account).to receive(:current).and_return(@account)

        # Mock the integrated_resources properly
        integrated_resource = double('Integrations::IntegratedResource',
                                     config_data: {},
                                     save!: true,
                                     remote_integratable_id: nil)
        allow(integrated_resource).to receive(:config_data=)
        integrated_resources_relation = double('ActiveRecord::Relation')
        allow(integrated_resources_relation).to receive(:find_by).and_return(integrated_resource)
        allow(integrated_resources_relation).to receive(:one?).and_return(true)
        allow(installed_application).to receive(:integrated_resources).and_return(integrated_resources_relation)
        allow(Account.current).to receive(:slack_app).and_return(installed_application)
        allow_any_instance_of(ServiceBot::Slack::SaveConfigs).to receive(:direct_call_or_upgrade?).and_return(false)

        virtual_agent_setup_url = "https://#{Account.current.host}/a/admin/slack/settings?setup=true"

        # stub
        put :callback, params: {}
        expect(response).to redirect_to virtual_agent_setup_url
      end

      it 'should render success message when servicebot slack onboarding is not enabled and virtual_agent_with_esm? is enabled' do
        # stub
        allow(Account).to receive(:current).and_return(@account)
        allow(Account.current).to receive(:slack_app).and_return(installed_application)
        allow_any_instance_of(Account).to receive(:virtual_agent_with_esm?).and_return(true)

        # stub
        virtual_agent_setup_url = "https://#{Account.current.host}/a/admin/slack/settings"
        put :callback, params: {}
        expect(response).to redirect_to virtual_agent_setup_url
      end

      it 'should render success message when servicebot slack onboarding is not enabled and virtual_agent_with_esm? is disabled' do
        # stub
        allow(Account).to receive(:current).and_return(@account)
        allow(Account.current).to receive(:slack_app).and_return(installed_application)
        allow_any_instance_of(Account).to receive(:virtual_agent_with_esm?).and_return(false)
        allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)

        # stub
        put :callback, params: {}
        expect(response).to redirect_to("https://#{Account.current.host}/a/admin/slack/settings")
      end

      it 'should render success message when servicebot slack onboarding is enabled and collaboration is not present initially' do
        # stub
        allow(Account).to receive(:current).and_return(@account)

        # Mock the integrated_resources properly
        integrated_resource = double('Integrations::IntegratedResource',
                                     config_data: {},
                                     save!: true,
                                     remote_integratable_id: nil)
        allow(integrated_resource).to receive(:config_data=)
        integrated_resources_relation = double('ActiveRecord::Relation')
        allow(integrated_resources_relation).to receive(:find_by).and_return(integrated_resource)
        allow(integrated_resources_relation).to receive(:one?).and_return(true)
        allow(installed_application).to receive(:integrated_resources).and_return(integrated_resources_relation)
        allow(Account.current).to receive(:slack_app).and_return(installed_application)

        allow_any_instance_of(ServiceBot::Slack::SaveConfigs).to receive(:app_upgrade?).and_return(false)
        allow_any_instance_of(ServiceBot::Slack::SaveConfigs).to receive(:direct_call_or_upgrade?).and_return(false)
        allow_any_instance_of(ServiceBot::Slack::SaveConfigs).to receive(:collaboration_config).and_return(false)
        allow(@controller).to(receive(:check_privilege).and_return(true))
        virtual_agent_setup_url = "https://#{Account.current.host}/a/admin/slack/settings?setup=true"
        put :callback, params: {}
        expect(response).to redirect_to virtual_agent_setup_url
      end

      it 'should render success message when servicebot slack onboarding is enabled and app_upgrade is true' do
        # stub

        allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_create).and_return(:true)
        @account.installed_applications.with_name('service_bot_slack').destroy_all
        input_data = { 'channel_id' => '1430', 'version' => '2' }
        input_options = { 'inputs' => input_data, 'notifications' => { 'ticket_status_change' => true, 'ticket_reply' => true, 'sr_approval' => true, 'change_approval' => true }, 'virtual_agent' => true, 'workspace_name' => 'workspace1'}
        installed_application = create_installed_applications({ configs: input_options, account_id: @account.id, application_name: 'service_bot_slack' })
        allow(Account).to receive(:current).and_return(@account)
        allow(Account.current).to receive(:slack_app).and_return(installed_application)
        BaseRedis::set_key_and_expiry(ServiceBot::Slack::InstallationConfigs.states_key, {
          upgrade_available: true
        }.to_json,
                                      15.minutes.to_i
        )
        virtual_agent_setup_url = "https://#{Account.current.host}/a/admin/slack/settings?setup=true"

        # stub

        put :callback, params: {}
        expect(response).to redirect_to virtual_agent_setup_url
      end
    end

    context 'when esm is enabled' do
      it 'should render success message when esm is not enabled' do
        # stub
        allow(Account).to receive(:current).and_return(@account)
        allow(Account.current).to receive(:slack_app).and_return(installed_application)
        allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_update).and_return(:true)
        allow_any_instance_of(Account).to receive(:virtual_agent_with_esm?).and_return(false)
        allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
        # stub
        put :callback, params: {}
        expect(response).to redirect_to("https://#{Account.current.host}/a/admin/slack/settings")
      end
    end

    context 'when account mode is MSP', account_mode: :msp do
      it 'renders the success message and redirects to /ws/:client_display_id/admin/slack/settings' do
        allow(Account).to receive(:current).and_return(@account)
        allow(Account.current).to receive(:slack_app).and_return(installed_application)
        allow_any_instance_of(Account).to receive(:installed_app_data).with(:service_bot_slack).and_return(installed_application)
        service_bot_settings_url = "https://#{Account.current.host}/ws/#{Client::MSP_CLIENT_DISPLAY_ID}/a/admin/slack/settings"
        put :callback, params: {}
        expect(response).to redirect_to service_bot_settings_url
      end
    end

    context 'error_code cases' do
      it 'should render failure message when slack is already_linked to another account' do
        virtual_agent_setup_url = "https://#{Account.current.host}/a/admin/slack/install"
        params = {error_code: :already_linked, redirect_url: virtual_agent_setup_url}
        put :callback, params: params
        expect(flash[:error]).to eq(I18n.t('integrations.service_bot.slack.already_linked'))
      end

      it 'should render failure message when slack oauth oauth incomplete' do
        params = {error_code: :access_denied}
        put :callback, params: params
        expect(flash[:error]).to eq(I18n.t('integrations.service_bot.slack.oauth_incomplete'))
      end

      it 'should render failure message - unknown error' do
        allow(@controller).to receive(:app_upgrade?).and_return(true)
        params = {error_code: :unknown}
        put :callback, params: params
        expect(flash[:error]).to eq(I18n.t('integrations.service_bot.slack.unknown'))
      end

      it 'should render failure message - unknown error and redirects to a/admin/slack when servicebot slack onboarding flag is enabled' do
        params = {error_code: :unknown}
        allow(Account).to receive(:current).and_return(@account)
        allow(Account.current).to receive(:slack_app).and_return(installed_application)
        allow(@controller).to receive(:app_upgrade?).and_return(true)

        # stub
        virtual_agent_setup_url = "https://#{Account.current.host}/a/admin/slack"
        put :callback, params: params
        expect(flash[:error]).to eq(I18n.t('integrations.service_bot.slack.unknown'))
        expect(response).to redirect_to virtual_agent_setup_url
      end

      it 'should render failure message - unknown error and redirects to a/admin/slack when virtual_agent_with_esm? flag is disabled' do
        params = {error_code: :unknown}
        allow(Account).to receive(:current).and_return(@account)
        allow(Account.current).to receive(:slack_app).and_return(installed_application)
        allow_any_instance_of(Account).to receive(:virtual_agent_with_esm?).and_return(false)

        # stub
        virtual_agent_setup_url = "https://#{Account.current.host}/a/admin/slack"
        put :callback, params: params
        expect(response).to redirect_to virtual_agent_setup_url
      end

      it 'should render failure message - unknown error and redirects to a/admin/slack when virtual_agent_with_esm? flag is enabled' do
        params = {error_code: :unknown}
        allow(Account).to receive(:current).and_return(@account)
        allow(Account.current).to receive(:slack_app).and_return(installed_application)
        allow_any_instance_of(Account).to receive(:virtual_agent_with_esm?).and_return(true)

        # stub
        virtual_agent_setup_url = "https://#{Account.current.host}/a/admin/slack"
        put :callback, params: params
        expect(response).to redirect_to virtual_agent_setup_url
      end

      context 'when account mode is MSP', account_mode: :msp do
        it 'renders the failure message and redirects to /ws/:client_display_id/admin/slack' do
          params = {error_code: :unknown}
          allow(Account).to receive(:current).and_return(@account)
          allow(Account.current).to receive(:slack_app).and_return(installed_application)
          allow_any_instance_of(Account).to receive(:installed_app_data).with(:service_bot_slack).and_return(installed_application)
          service_bot_setup_url = "https://#{Account.current.host}/ws/#{Client::MSP_CLIENT_DISPLAY_ID}/a/admin/slack"
          put :callback, params: params
          expect(flash[:error]).to eq(I18n.t('integrations.service_bot.slack.unknown'))
          expect(response).to redirect_to service_bot_setup_url
        end
      end
    end

    context 'new installed app' do
      let(:save_configs_instance) { instance_double(ServiceBot::Slack::SaveConfigs) }

      it 'sets up a new installed app if none exists' do
        allow_any_instance_of(ServiceBot::Slack::SaveConfigs).to receive(:app_upgrade?).and_return(false)
        allow_any_instance_of(ServiceBot::Slack::SaveConfigs).to receive(:direct_call_or_upgrade?).and_return(false)
        allow_any_instance_of(ServiceBot::Slack::SaveConfigs).to receive(:installed_app).and_return(nil)
        allow_any_instance_of(ServiceBot::Slack::SaveConfigs).to receive(:call)
        allow(@controller).to(receive(:check_privilege).and_return(true))
        virtual_agent_setup_url = "https://#{Account.current.host}/a/admin/slack/settings?setup=true"
        put :callback, params: {}
        expect(response).to redirect_to virtual_agent_setup_url
      end

      it 'creates a new installed app if  present' do
        allow_any_instance_of(ServiceBot::Slack::SaveConfigs).to receive(:app_upgrade?).and_return(false)
        allow_any_instance_of(ServiceBot::Slack::SaveConfigs).to receive(:call)
        allow_any_instance_of(ServiceBot::Slack::SaveConfigs).to receive(:direct_call_or_upgrade?).and_return(false)
        allow(@controller).to(receive(:check_privilege).and_return(true))
        virtual_agent_setup_url = "https://#{Account.current.host}/a/admin/slack/settings?setup=true"
        put :callback, params: {}
        expect(response).to redirect_to virtual_agent_setup_url
      end
    end
  end

  context 'when new installation for slack triggers' do
    before do
      BaseRedis::set_key_and_expiry(ServiceBot::Slack::InstallationConfigs.states_key, {
        virtual_agent: true
      }.to_json, 15.minutes.to_i)

      # Mock Account.current and integrated_resources properly
      allow(Account).to receive(:current).and_return(@account)

      integrated_resource = double('Integrations::IntegratedResource',
                                   config_data: {},
                                   save!: true,
                                   remote_integratable_id: nil)
      allow(integrated_resource).to receive(:config_data=)
      integrated_resources_relation = double('ActiveRecord::Relation')
      allow(integrated_resources_relation).to receive(:find_by).and_return(integrated_resource)
      allow(integrated_resources_relation).to receive(:one?).and_return(true)
      allow(installed_application).to receive(:integrated_resources).and_return(integrated_resources_relation)
      allow(Account.current).to receive(:slack_app).and_return(installed_application)

      allow(@controller).to receive(:check_privilege).and_return(true)
    end
    it 'enable all gen AI flags' do
      [:servicebot_chatgpt, :conversational_support_in_slack_channel, :conversational_support_in_msteams_channel, :multiturn_support_in_slack_channel, :slack_dm_thread_support, :virtual_agent_v3].each do |feature_flag|
        expect(Account.current.send("#{feature_flag}?")).to eq(false)
      end
      put :callback, params: {}
      [:servicebot_chatgpt, :conversational_support_in_slack_channel, :conversational_support_in_msteams_channel, :multiturn_support_in_slack_channel, :slack_dm_thread_support, :virtual_agent_v3].each do |feature_flag|
        expect(Account.current.send("#{feature_flag}?")).to eq(true)
      end
    end

    it 'adds testing config' do
      expect(ServiceBot::DefaultVaTestingConfig).to receive(:new).with(:slack, an_instance_of(Hash)).and_call_original
      expect_any_instance_of(ServiceBot::DefaultVaTestingConfig).to receive(:call).and_call_original
      put :callback, params: {}
    end

  end

  describe '#edit' do
    it 'redirect to slack settings page with workspace id' do
      allow(Account).to receive(:current).and_return(@account)
      allow(Account.current).to receive(:slack_app).and_return(installed_application)
      allow_any_instance_of(Account).to receive(:virtual_agent_with_esm?).and_return(true)
      virtual_agent_setup_url = "https://#{Account.current.host}/a/admin/slack/settings?workspace_id=ABCD1234"
      put :edit, params: {channel_unique_id: 'ABCD1234'}
      expect(response).to redirect_to virtual_agent_setup_url
    end

    it 'should render success message when esm is enabled' do
      # stub
      allow(Account).to receive(:current).and_return(@account)
      allow(Account.current).to receive(:slack_app).and_return(installed_application)
      allow_any_instance_of(Account).to receive(:virtual_agent_with_esm?).and_return(true)
      # stub

      virtual_agent_setup_url = "https://#{Account.current.host}/a/admin/slack/settings"
      put :edit, params: {}
      expect(response).to redirect_to virtual_agent_setup_url
    end

    it 'should render success message when esm is not enabled' do
      # stub
      allow(Account).to receive(:current).and_return(@account)
      allow(Account.current).to receive(:slack_app).and_return(installed_application)
      allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_update).and_return(:true)
      allow_any_instance_of(Account).to receive(:virtual_agent_with_esm?).and_return(false)
      allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
      # stub

      put :edit, params: {}
      expect(response).to redirect_to("https://#{Account.current.host}/a/admin/slack/settings")
    end

    it 'should render failure message when slack is already_linked to another account' do
      params = {error_code: :already_linked}
      put :edit, params: params
      expect(flash[:error]).to eq(I18n.t('integrations.service_bot.slack.already_linked'))
    end

    it 'should render failure message when slack oauth oauth incomplete' do
      params = {error_code: :access_denied}
      put :edit, params: params
      expect(flash[:error]).to eq(I18n.t('integrations.service_bot.slack.oauth_incomplete'))
    end

    it 'should render failure message - unknown error' do
      params = {error_code: :unknown}
      put :edit, params: params
      expect(flash[:error]).to eq(I18n.t('integrations.service_bot.slack.unknown'))
    end
  end

  describe '#update' do
    it 'should successfully update' do
      # stub
      allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_update).and_return(true)
      # stub

      put :update, params: { slack: { notifications: {ticket_status_change: true}, virtual_agent: true}}
      expect(flash[:notice]).to eq(I18n.t('flash.application.update.success'))
    end

    it 'should render failure message' do
      # stub
      allow(Account).to receive(:current).and_return(@account)
      allow(Account.current).to receive(:slack_app).and_return(installed_application)
      allow_any_instance_of(Integrations::InstalledApplication).to receive(:save).and_return(false)
      # stub

      put :update, params: {slack: {}}, as: :json
      expect(flash[:error]).to eq(I18n.t('flash.application.update.error'))
    end

    it 'calls create and delete whitelist channels on successful update' do
      application = installed_application
      allow(Account).to receive(:current).and_return(@account)
      allow(Account.current).to receive(:slack_app).and_return(installed_application)
      allow(application).to receive(:marketplace_app_update).and_return(:true)
      allow(ServiceBot::Slack::CreateWhitelistGroupsService).to receive(:new).and_return(double(call: true))
      allow(ServiceBot::Slack::DeleteWhitelistGroupsService).to receive(:new).and_return(double(call: true))
      params = {slack: { notifications: {ticket_status_change: true}, virtual_agent: true, existing_whitelist_groups: %w[1234 2345], new_whitelist_groups: ['4567']}}
      put :update, params: params
      expect(ServiceBot::Slack::DeleteWhitelistGroupsService).to have_received(:new)
      expect(ServiceBot::Slack::CreateWhitelistGroupsService).to have_received(:new)
    end

    it 'skip create and delete whitelist channels on unsuccessful update' do
      installed_application
      allow(Account).to receive(:current).and_return(@account)
      allow_any_instance_of(Integrations::InstalledApplication).to receive(:app_updates).and_return(false)
      allow(Account.current).to receive(:slack_app).and_return(installed_application)
      allow(Integrations::InstalledApplication).to receive(:save).and_return(false)
      allow(ServiceBot::Slack::CreateWhitelistGroupsService).to receive(:new).and_return(double(call: true))
      allow(ServiceBot::Slack::DeleteWhitelistGroupsService).to receive(:new).and_return(double(call: true))
      params = {slack: { notifications: {ticket_status_change: true}, virtual_agent: true, existing_whitelist_groups: %w[1234 2345], new_whitelist_groups: ['4567']}}
      put :update, params: params
      expect(ServiceBot::Slack::DeleteWhitelistGroupsService).not_to have_received(:new)
      expect(ServiceBot::Slack::CreateWhitelistGroupsService).not_to have_received(:new)
    end

    context 'accepts auto_incident_creation as valid params' do
      it 'updates configs with auto_incident_creation as true when true is passed in the params' do
        allow(Account).to receive(:current).and_return(@account)
        allow(Account.current).to receive(:slack_app).and_return(installed_application)
        allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_update).and_return(:true)
        params = { slack: { auto_incident_creation: true } }
        put :update, params: params
        expect(response).to be_successful
        expect(installed_application['configs'].dig('auto_incident_creation')).to eq('true')
      end

      it 'updates configs with auto_incident_creation as false when false is passed in the params' do
        allow(Account).to receive(:current).and_return(@account)
        allow(Account.current).to receive(:slack_app).and_return(installed_application)
        allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_update).and_return(:true)
        params = { slack: { auto_incident_creation: false } }
        put :update, params: params
        expect(response).to be_successful
        expect(installed_application['configs'].dig('auto_incident_creation')).to eq('false')
      end
    end
  end
end

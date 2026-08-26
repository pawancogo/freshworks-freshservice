require 'spec_helper'

describe Integrations::MsteamsController do
    setup :activate_authlogic
    include ChatbotSettingsHelper

    def stub_msteams_installation_redis_states(hash)
      states_key = Redis::RedisKeys::SERVICEBOT_STATES % {
        channel_type: :msteams,
        account_id: @account.id,
        user_id: User.current.id
      }
      allow(BaseRedis).to receive(:get_key).and_wrap_original do |method, key|
        ( key == states_key ) ? hash.to_json : method.call(key)
      end
    end

    before(:each) do
      FRESHCHANNEL_CONFIG[:pod] = 'us-east-1'
      @account.reload
      allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_create).and_return(:true)
      allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_update).and_return(:true)
      allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_delete).and_return(:true)
      allow_any_instance_of(Integrations::IntegratedResource).to receive(:marketplace_app_create).and_return(:true)
      allow_any_instance_of(Integrations::IntegratedResource).to receive(:marketplace_app_update).and_return(:true)
      allow_any_instance_of(Integrations::IntegratedResource).to receive(:marketplace_app_delete).and_return(:true)
    end

        describe "#GET new " do
          before(:each) do
            login_admin
            @portal = @account.main_portal
          end
          context 'when virtual_agent feature is enabled' do
            it 'redirects to virtual agent' do
              allow_any_instance_of(Account).to receive(:virtual_agent_with_esm?).and_return(true)
              get :new
              expect(response).to redirect_to("https://#{Account.current.host}/a/admin/msteams/settings")
            end
          end
          context 'when virtual_agent feature is not enabled' do
            it "renders new ms teams integration configuration page" do
              allow_any_instance_of(Account).to receive(:virtual_agent_with_esm?).and_return(false)
              allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_create).and_return(:true)
              allow_any_instance_of(Portal).to receive(:favicon_url_from_cache).and_return('https://sample.png')
              get :new
              expect(response.body).to include('msteams')
            end
          end
          context 'when there is no app installed currently' do
            it 'renders install error' do
              allow(controller).to receive(:current_installed_app).and_return(nil)
              get :new
              expect(response).to redirect_to(integrations_applications_path)
              expect(request.flash[:error]).to eq(I18n.t(:'flash.application.install.error'))
            end
          end
        end
        describe '#GET oauth' do
          before(:each) do
            login_admin
            @portal = @account.main_portal
          end
          it 'should redirect to microsoft oauth' do
            microsoft_oauth_url = "https://login.microsoftonline.com/common/oauth2/v2.0/authorize?client_id=#{SERVICE_BOT_CONFIG['msteams']['client_id']}&response_type=code&redirect_uri=https://api.freshchannel.freshpo.com/api/v2/webhook/msteams/oauth/#{SERVICE_BOT_CONFIG['msteams']['app_id']}&response_mode=query&scope=https://graph.microsoft.com/.default offline_access&state=1234&prompt=consent"
            allow_any_instance_of(IntegrationServices::Services::Freshconnect::CreateProductAccount).to receive(:call).and_return(true)
            allow_any_instance_of(IntegrationServices::Services::ServiceBot::MsteamsOauthUrlGenerator).to receive(:call).and_return(microsoft_oauth_url)
            get :oauth
            response.should redirect_to microsoft_oauth_url
          end
        end
        describe '#GET callback' do
          before(:each) do
            login_admin
            @portal = @account.main_portal
          end

          context 'when msteams unified entry is enabled' do
            context 'when there is no error' do
              context 'when it is an app upgrade' do
                it 'should redirect to msteams settings url with setup=true' do
                  stub_msteams_installation_redis_states({ app_upgrade: true })
                  get :callback
                  response.should redirect_to("https://#{@request.host}/a/admin/msteams/settings")
                end
              end
              context 'when non app upgrade scenario' do
                it 'should redirect to msteams settings url' do
                  stub_msteams_installation_redis_states({ app_upgrade: false, virtual_agent: true })
                  get :callback
                  response.should redirect_to("https://#{@request.host}/a/admin/msteams/settings?setup=true")
                end
              end

              context 'when virtual_agent is set to false during installation' do
                it 'should redirect to msteams settings url' do
                  stub_msteams_installation_redis_states({ app_upgrade: false, virtual_agent: false })
                  get :callback
                  response.should redirect_to("https://#{@request.host}/a/admin/msteams/settings?setup=true")
                end
              end

              context 'when virtual_agent is set to true during installation' do
                it 'should redirect to msteams settings url' do
                  stub_msteams_installation_redis_states({ app_upgrade: false, virtual_agent: true })
                  get :callback
                  response.should redirect_to("https://#{@request.host}/a/admin/msteams/settings?setup=true")
                  expect(Account.current.configs.freddy.config.dig(:va_summarize)).to be true
                end
              end

              context 'testing mode configs' do
                it 'it adds testing config' do
                  allow_any_instance_of(Account).to receive(:msteams_unified_entry?).and_return(true)
                  stub_msteams_installation_redis_states({ app_upgrade: false, virtual_agent: true })
                  expect(ServiceBot::DefaultVaTestingConfig).to receive(:new).with(:ms_teams, an_instance_of(Hash)).and_call_original
                  expect_any_instance_of(ServiceBot::DefaultVaTestingConfig).to receive(:call).and_call_original
                  get :callback
                  response.should redirect_to("https://#{@request.host}/a/admin/msteams/settings?setup=true")
                  expect(Account.current.configs.freddy.config.dig(:va_summarize)).to be true
                  expect(Account.current.installed_applications.first.configs[:inputs][:testing_mode]). to be true
                end
              end
            end
            context 'when there is an error' do
              it 'should redirect to msteams install page with error' do
                get :callback, params: { error_code: 'unauthorized_client' }
                response.should redirect_to("https://#{@request.host}/a/admin/msteams")
                request.flash[:error].should eql I18n.t(:'integrations.service_bot.msteams.unauthorized_client')
              end
            end
          end

          context 'when account mode is MSP', account_mode: :msp do
            before do
              stub_msteams_installation_redis_states({ app_upgrade: false, virtual_agent: false })
              allow_any_instance_of(Account).to receive(:ms_teams_v2?).and_return(true)
              allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
            end

            it 'renders the success message and redirects to /ws/:client_display_id/admin/msteams/settings' do
              get :callback, params: { channel_unique_id: 'c12f95bc-0e41-4484-8c72-cc51098e9730' }
              expect(response).to redirect_to("https://#{@request.host}/ws/#{Client::MSP_CLIENT_DISPLAY_ID}/a/admin/msteams/settings?setup=true")
            end
          end
        end
        describe "hitting the controller actions without installing the app" do
          before(:each) do
            login_admin
            @portal = @account.main_portal
          end
          it "should redirect to applications/index page on hitting edit action explicitly" do
              allow_any_instance_of(User).to(receive(:privileged_workspaces_cache).and_return([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]))
              unless @account.installed_app_data(:msteams).nil?
                  stub_request(:any, "http://54d77271.ngrok.io/fs/uninstall").to_return(status: 200, body: "", headers: {})
                  @account.installed_app_data(:msteams).destroy
              end
              allow_any_instance_of(Account).to receive(:virtual_agent_with_esm?).and_return(false)
              get :edit
              response.should redirect_to("https://#{@request.host}/a/admin/msteams/settings?setup=true")
              request.flash[:error].should eql I18n.t(:'integrations.msteams.message.no_app_found')
          end

          context 'when account mode is MSP', account_mode: :msp do
            context 'when app is installed' do
              before do
                stub_request(:any, 'http://54d77271.ngrok.io/fs/install').to_return(status: 200, body: '', headers: {})
                install_msteams
              end

              it 'redirects to /ws/:client_display_id/admin/msteams/settings on hitting edit action' do
                get :edit
                expect(response).to redirect_to("https://#{@request.host}/ws/#{Client::MSP_CLIENT_DISPLAY_ID}/a/admin/msteams/settings")
              end
            end
          end
        end
        describe '#POST actions {install, edit}' do
          before(:each) do
            login_admin
            @portal = @account.main_portal
          end
            context '#When Virtual Agent feature is disabled' do

              before_all do
                @account.features.where(type: 'VirtualAgentFeature').each { |feature| feature.destroy }
              end

              it 'should update and redirect to integrations page when updated from integrations' do
                allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_update).and_return(:true)
                put :update, params: {'configs' => msteams_config_params, 'virtual_agent_admin' => 'false'}
                response.should redirect_to("https://#{@request.host}/a/admin/msteams/settings?setup=true")
              end

              context 'when existing whitelisted channels are deleted' do
                it 'deletes whitelist channels' do
                  allow(ServiceBot::Actions::DeleteWhitelistGroups).to receive(:new).and_return(double(call: true))
                  stub_request(:any, 'http://54d77271.ngrok.io/fs/install').to_return(status: 200, body: '', headers: {})
                  install_msteams
                  put :update, params: {'configs' => msteams_config_params, 'existing_whitelist_groups' => [1234], 'new_whitelist_groups' => []}
                  expect(ServiceBot::Actions::DeleteWhitelistGroups).to have_received(:new).with({group_ids: ['1234'], realm: 'ms_teams'})
                end
              end

              context 'when new whitelisted channels are added' do
                it 'creates whitelist channels' do
                  allow(ServiceBot::Actions::CreateWhitelistGroups).to receive(:new).and_return(double(call: true))
                  stub_request(:any, 'http://54d77271.ngrok.io/fs/install').to_return(status: 200, body: '', headers: {})
                  install_msteams
                  put :update, params: {'configs' => msteams_config_params, 'existing_whitelist_groups' => [], 'new_whitelist_groups' => [1234]}
                  expect(ServiceBot::Actions::CreateWhitelistGroups).to have_received(:new).with({group_ids: ['1234'], realm: 'ms_teams'})
                end
              end

              context 'when existing and new whitelisted channels are different' do
                it 'creates and deletes whitelist channels' do
                  allow(ServiceBot::Actions::CreateWhitelistGroups).to receive(:new).and_return(double(call: true))
                  allow(ServiceBot::Actions::DeleteWhitelistGroups).to receive(:new).and_return(double(call: true))
                  stub_request(:any, 'http://54d77271.ngrok.io/fs/install').to_return(status: 200, body: '', headers: {})
                  install_msteams
                  put :update, params: {'configs' => msteams_config_params, 'existing_whitelist_groups' => [1234], 'new_whitelist_groups' => [4567]}
                  expect(ServiceBot::Actions::CreateWhitelistGroups).to have_received(:new).with({group_ids: ['4567'], realm: 'ms_teams'})
                  expect(ServiceBot::Actions::DeleteWhitelistGroups).to have_received(:new).with({group_ids: ['1234'], realm: 'ms_teams'})
                end
              end

              context 'when existing and new whitelisted channels are same' do
                it 'skips create or delete whitelist channels' do
                  allow(ServiceBot::Actions::CreateWhitelistGroups).to receive(:new).and_return(double(call: true))
                  allow(ServiceBot::Actions::DeleteWhitelistGroups).to receive(:new).and_return(double(call: true))
                  stub_request(:any, 'http://54d77271.ngrok.io/fs/install').to_return(status: 200, body: '', headers: {})
                  install_msteams
                  put :update, params: {'configs' => msteams_config_params, 'existing_whitelist_groups' => [1234], 'new_whitelist_groups' => [1234]}
                  expect(ServiceBot::Actions::CreateWhitelistGroups).not_to have_received(:new)
                  expect(ServiceBot::Actions::DeleteWhitelistGroups).not_to have_received(:new)
                end
              end

              context 'when existing and new whitelisted channels are empty' do
                it 'skips create or delete whitelist channels' do
                  allow(ServiceBot::Actions::CreateWhitelistGroups).to receive(:new).and_return(double(call: true))
                  allow(ServiceBot::Actions::DeleteWhitelistGroups).to receive(:new).and_return(double(call: true))
                  stub_request(:any, 'http://54d77271.ngrok.io/fs/install').to_return(status: 200, body: '', headers: {})
                  install_msteams
                  put :update, params: {'configs' => msteams_config_params, 'existing_whitelist_groups' => [], 'new_whitelist_groups' => []}
                  expect(ServiceBot::Actions::CreateWhitelistGroups).not_to have_received(:new)
                  expect(ServiceBot::Actions::DeleteWhitelistGroups).not_to have_received(:new)
                end
              end
            end

            context '#When Virtual Agent feature is enabled' do

              before_all do
                @account.features.virtual_agent.create
              end

              it 'should update and redirect to virtual agent setup servicebot page when updated from virtual agent msteams setup page' do
                allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_update).and_return(:true)
                stub_request(:any, 'http://54d77271.ngrok.io/fs/install').to_return(status: 200, body: '', headers: {})
                stub_request(:any, "http://54d77271.ngrok.io/fs/uninstall").to_return(status: 200, body: '', headers: {})
                install_msteams
                put :update, params: {'configs' => msteams_config_params, 'virtual_agent_admin' => 'true'}
                expect(response).to redirect_to("https://#{Account.current.host}/a/admin/msteams/settings?setup=true")
              end

              it "edit action (after installation) renders msteams configuration page" do
                allow_any_instance_of(Account).to receive(:virtual_agent_with_esm?).and_return(true)
                stub_request(:any, 'http://54d77271.ngrok.io/fs/install').to_return(status: 200, body: '', headers: {})
                stub_request(:any, "http://54d77271.ngrok.io/fs/uninstall").to_return(status: 200, body: '', headers: {})
                install_msteams
                get :edit
                expect(response).to redirect_to("https://#{Account.current.host}/a/admin/msteams/settings")
              end

              context 'when msteams is enabled' do
                it 'edit action redirects to new msteams settings page' do
                  allow_any_instance_of(Account).to receive(:virtual_agent_with_esm?).and_return(true)
                  stub_request(:any, 'http://54d77271.ngrok.io/fs/install').to_return(status: 200, body: '', headers: {})
                  install_msteams
                  get :edit
                  expect(response).to redirect_to("https://#{@request.host}/a/admin/msteams/settings")
                end
              end
            end
        end

        def msteams_config_params
            params =  {

                "agent_updated" => "1",
                "reply_added" => "1",
                "note_added" => "1",
                "status_or_priority_changed" => "1",
                "group_updated" => "1",
                "service_request" => "1"
            }
            params
        end

        def redis_key empty_token=false
            config_params = {
              "tenant_id" => "6cdfee3a-1922-41c3-8e74-f4ae694fae8a",
              'app_name' => 'msteams'
              # 'bot_token' => "xoxb-303749836836-S31RRaD3vmYvpXK0GG1Q32ma"
            }
            config_params['oauth_token'] = empty_token ? "" : "FFJGYHH88vvi8QYezg34pcXv4+7FmW4zdJCt37xhauBbT5FS5S+izsPFgBYGaJ/7KwEdQGEbUQwQMQItHmq4rg=="
            #Me165ec27-c114-9698-9adc-bb15c8d575a5&state=d3fa3604d0fb0dfa43afcbb17428a1f5225e8bdd2b7720da
            # oFOoyBSlosoLST8XWozcGAs9pV6qAyEguGIychq5QGbvTn/6gHby/yp9uR+S6btG5dNb8A6BHh/cw52AuLKSKA==
            key_options = { :account_id => @account.id, :provider => 'msteams', :user_id => @agent.id}
            # key_spec = Redis::KeySpec.new(Redis::RedisKeys::SSO_AUTH_REDIRECT_OAUTH, key_options)
            key_spec = Redis::KeySpec.new(Redis::RedisKeys::APPS_AUTH_REDIRECT_OAUTH, key_options)
            Redis::KeyValueStore.new(key_spec, config_params.to_json, {:group => :integration, :expire => 3600})
        end

        def uninstall_msteams
          stub_request(:any, "http://54d77271.ngrok.io/fs/uninstall").to_return(status: 200, body: "", headers: {})
          allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_delete).and_return(:true)
          @account.installed_applications.with_name("msteams").each { |installed_app| installed_app.destroy }
        end

        def install_msteams
          application_id = Integrations::Application.find_by(name: 'msteams')&.id || 35
          @ms_config = {inputs: {app_name: 'msteams', tenant_id: '6cdfee3a-1922-41c3-8e74-f4ae694fae8a', channel_id: 1094}}
          installed_application = FactoryBot.build(:installed_application, application_id: application_id, account_id: @account.id, configs: @ms_config)
          installed_application.save
          remote_integ_mapping(installed_application)
          installed_application
        end

        def remote_integ_mapping(installed_application)
          remote_integ_map = Integrations::MsteamsRemoteId.new
          remote_integ_map.account_id = installed_application.account_id
          remote_integ_map.remote_id = installed_application.configs[:inputs]['tenant_id']
          remote_integ_map.save
        end
end

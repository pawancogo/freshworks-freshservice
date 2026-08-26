require 'spec_helper'

describe Integrations::SlackV2Controller do
  setup :activate_authlogic

  before do
    @account.reload
  	log_in(@agent)
  	@portal = @account.main_portal
  	allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_create).and_return(:true)
  	allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_delete).and_return(:true)
  	allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_update).and_return(:true)
  end

	describe "#GET oauth" do

	  	it "redirect to slack" do
	  		get :oauth
	  		should redirect_to "#{AppConfig[:integrations_url][Rails.env]}/auth/slack?origin=id%3D#{@account.id}%26portal_id%3D#{@portal.id}%26user_id%3D#{@agent.id}"
	  	end
  	end

	describe "#GET new" do

	  	it "renders new slack configuration page" do
	  		allow_any_instance_of(Integrations::SlackV2Controller).to receive(:get_auth_info).and_return({ auth_info: {"ok" => true, "url" => "https://fsdemoteam.slack.com/", "team" => "fsdemo", "user" => "bharath", "team_id" => "T2A0X8M4L", "user_id" => "U29V301GB"}, error: false})
  			allow_any_instance_of(IntegrationServices::Services::SlackService).to receive(:receive_channels).and_return({ channels: { public: [{"name" => "#general", "id" => "C2A19M3BR"}, {"name" => "#random", "id" => "C2A105MPA"}], private: [{"name" => "#general1", "id" => "C2A19M3BE"}] }, error: false })
    		allow_any_instance_of(Integrations::SlackV2Controller).to receive(:get_enterprise_id).and_return(nil)
	  		redis_key.set_key
	  		get :new
	  		response.should render_template "integrations/applications/slack_v2_settings"
	  		response.body.should =~ /install/
	  	end

	  	it "renders applications index page when api request fails" do
        allow_any_instance_of(User).to(receive(:privileged_workspaces_cache).and_return([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]))
	  		redis_key(true).set_key
	  		get :new
	  		should redirect_to integrations_applications_url
	  		request.flash[:error].should eql "Slack reports the following error : Error message: not_authed"
	  	end

	  	it "renders application index page when there is no key in redis" do
        allow_any_instance_of(User).to(receive(:privileged_workspaces_cache).and_return([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]))
	  		redis_key.remove_key
	  		get :new
	  		should redirect_to integrations_applications_url
	  		flash[:error] =~ /Error in enabling the integration./
	  	end

	  	it "renders application index page when slack api call fails" do
        allow_any_instance_of(User).to(receive(:privileged_workspaces_cache).and_return([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]))
	  		allow_any_instance_of(Integrations::SlackV2Controller).to receive(:get_auth_info).and_return({ auth_info: {"ok" => true, "url" => "https://fsdemoteam.slack.com/", "team" => "fsdemo", "user" => "bharath", "team_id" => "T2A0X8M4L", "user_id" => "U29V301GB"}, error: false})
  			allow_any_instance_of(IntegrationServices::Services::SlackService).to receive(:receive_channels).and_return({ channels: {}, error: true, error_message: 'Get channel list failed.' })
    		allow_any_instance_of(Integrations::SlackV2Controller).to receive(:get_enterprise_id).and_return(nil)
	  		redis_key.set_key
	  		get :new
	  		should redirect_to integrations_applications_url
	  		flash[:error] =~ /Get channel list failed./
	  	end
    end

  	describe "Slack actions (create_ticket, update, edit, add_slack_agent)" do

  		before do
				@account.reload
  			allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_create).and_return(:true)
  			@slack_app = FactoryBot.build(
                                        :installed_application,
                                        application_id: Integrations::Application.find_by(name: 'slack').id,
                                        account_id: @account.id,
	                                      configs: { inputs: slack_config_params(true) }
    		                              )
    		@slack_app.save
  		end

	  	it "renders edit slack configuration page" do
  			allow_any_instance_of(IntegrationServices::Services::SlackService).to receive(:receive_channels).and_return({ channels: { public: [{"name" => "#general", "id" => "C2A19M3BR"}, {"name" => "#random", "id" => "C2A105MPA"}], private: [{"name" => "#general1", "id" => "C2A19M3BE"}] }, error: false})
    		allow_any_instance_of(Integrations::SlackV2Controller).to receive(:get_enterprise_id).and_return(nil)
	  		get :edit
	  		response.should render_template "integrations/applications/slack_v2_settings"
	  		response.body.should =~ /update/
	  	end

	  	it "#POST create_ticket renders error message when agent doesn't store the token" do
	  		post :create_ticket, params: create_ticket_params
	  		JSON.parse(response.body)["text"].should eql I18n.t('integrations.slack_v2.message.missing_remote_token')
	  	end

	  	it '#GET add_slack_agent' do
	  		allow_any_instance_of(Integrations::SlackV2Controller).to receive(:get_auth_info).and_return({auth_info: {"ok" => true, "url" => "https://fsdemoteam.slack.com/", "team" => "fsdemo", "user" => "bharath", "team_id" => "T2A0X8M4L", "user_id" => "U29V301GB"}, error: false})
	  		redis_key.set_key
	  		toggle_slash_command(false)
	  		get :add_slack_agent
	  		response.should redirect_to edit_profile_path(@agent)
	  		@slack_app.user_credentials.find_by(user_id: @agent.id).should be_nil
	  		request.flash[:error].should eql I18n.t('integrations.slack_v2.message.slack_token_failure')
	  		toggle_slash_command
	  	end

	  	it '#GET add_slack_agent fails' do
	  		allow_any_instance_of(Integrations::SlackV2Controller).to receive(:get_auth_info).and_return({auth_info: {"ok" => true, "url" => "https://fsdemoteam.slack.com/", "team" => "fsdemo", "user" => "bharath", "team_id" => "T2A0X8M4L", "user_id" => "U29V301GB"}, error: false})
	  		redis_key.set_key
	  		get :add_slack_agent
	  		response.should redirect_to edit_profile_path(@agent)
	  		@slack_app.user_credentials.find_by(user_id: @agent.id).should_not be_nil
	  	end

	  	it "#POST create_ticket renders error message when slash command disabled" do
	  		toggle_slash_command(false)
	  		post :create_ticket, params: create_ticket_params
	  		JSON.parse(response.body)["text"].should eql I18n.t('integrations.slack_v2.message.disable_slash_command')
	  		toggle_slash_command
	  	end

	  	it "#POST create_ticket renders error message when initiated from channels" do
	  		post :create_ticket, params: create_ticket_params("channel")
	  		JSON.parse(response.body)["text"].should eql I18n.t('integrations.slack_v2.message.invalid_channel')
	  	end

	  	it '#POST create_ticket' do
				allow_any_instance_of(Integrations::SlackV2Controller).to receive(:check_remote_user).and_return(true)
	  		prev_count = 0
	  		Sidekiq::Worker.clear_all
				Sidekiq::Testing.fake! do
	  			post :create_ticket, params: create_ticket_params
					expect(Integrations::OperationsHandlerWorker::SlackWorker.jobs.size).to be_eql(prev_count + 1)
	  			JSON.parse(response.body)['text'].should eql I18n.t('integrations.slack_v2.message.action_queued')
        end
	  	end

	  	it "#PUT update slack" do
        allow_any_instance_of(User).to(receive(:privileged_workspaces_cache).and_return([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]))
        allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_update).and_return(:true)
        put :update, params: { 'configs' => slack_config_params('0', true) }
        response.should redirect_to integrations_applications_url
        flash = I18n.t('flash.application.update.success')
        request.flash[:notice] =~ /#{flash}/
        @slack_app.reload
        @slack_app.configs_allow_slash_command.should eql false
	  	end

  		it "#PUT update slack fails to update" do
        allow_any_instance_of(User).to(receive(:privileged_workspaces_cache).and_return([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]))
  		  initial = @slack_app.configs_allow_slash_command
				allow_any_instance_of(Integrations::InstalledApplication).to receive(:save!).and_raise('Exception')
  		  put :update, params: { "configs" => slack_config_params("1",true) }
  		  response.should redirect_to integrations_applications_url
  		  request.flash[:error].should eql I18n.t('flash.application.update.error')
  		  @slack_app.configs_allow_slash_command.should eql initial
  		end

  	end

	describe '#POST install' do

	  	it "should install slack" do
        allow_any_instance_of(User).to(receive(:privileged_workspaces_cache).and_return([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]))
        redis_key.set_key
        post :install, params: { "configs" => slack_config_params("1", true) }
        response.should redirect_to integrations_applications_url
        flash = I18n.t(:'flash.application.install.success')
        request.flash[:notice].should eql "#{flash}"
        @account.installed_app_data(:slack).should_not be_nil
	  	end

	  	it "should fail to install" do
        allow_any_instance_of(User).to(receive(:privileged_workspaces_cache).and_return([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]))
	  		post :install, params: { "configs" => slack_config_params("1", true) }
	  		response.should redirect_to integrations_applications_url
	  		flash = I18n.t('flash.application.install.error')
	  	end
	end

	describe "hitting the controller actions without installing the app" do
		it "should redirect to applications/index page on hitting edit action explicitly" do
      allow_any_instance_of(User).to(receive(:privileged_workspaces_cache).and_return([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]))
			get :edit
			expect(response).to redirect_to '/integrations/applications'
			expect(flash[:error]).to eql "Application is not enabled!"
		end

		it "should redirect to agent path on hitting add_slack_agent action explicitly" do
			allow_any_instance_of(Integrations::SlackV2Controller).to receive(:get_auth_info).and_return({auth_info: {"ok" => true, "url" => "https://fsdemoteam.slack.com/", "team" => "fsdemo", "user" => "bharath", "team_id" => "T2A0X8M4L", "user_id" => "U29V301GB"}, error: false})
			redis_key.set_key
			get :add_slack_agent
			expect(response).to redirect_to edit_profile_path(@agent)
			expect(flash[:error]).to eql "Application is not enabled!"
		end
	end

  	def create_ticket_params(channel_name = "directmessage",token = "hVVHaOQXTD5Z4l2oBy5FcUa8")
  		{
  			'token': token,
  			'team_id': 'T2A0X8M4L',
  			'user_id': 'U29V301GB',
  			'channel_name': channel_name,
  			'text': '',
  			'user_name': Faker::Lorem.characters(number: 30),
  			'channel_id': 'C2A105MPA'
  		}
  	end

	def slack_config_params allow_slash_command, action=false
		allow_dm = action ? "1" : true
		params = {
		"public_channels" => ["C2A105MPA"],
		"public_labels" => "#general",
		"private_channels" => ["G9L2GGLQ5"],
	    "private_labels" => "#p1",
		"allow_dm" => allow_dm,
		"allow_slash_command" => allow_slash_command,
		"team_id"=> "T2A0X8M4L"
		}
		unless action
			params['oauth_token'] = 'dummytoken'
			params["bot_token"] = "dummytoken"
		end
		params
	end

	def toggle_slash_command(on = true)
		@slack_app.configs_allow_slash_command = on
  		@slack_app.save
  		@slack_app.reload
	end

  	def redis_key empty_token=false
	  	config_params = {
	      'app_name' => 'slack',
	      'bot_token' => "dummytoken"
	    }
	    config_params['oauth_token'] = empty_token ? '' : 'dummytoken'
	  	key_options = { :account_id => @account.id, :provider => 'slack', :user_id => @agent.id}
		key_spec = Redis::KeySpec.new(Redis::RedisKeys::SSO_AUTH_REDIRECT_OAUTH, key_options)
		Redis::KeyValueStore.new(key_spec, config_params.to_json, {:group => :integration, :expire => 3600})
 	end
end
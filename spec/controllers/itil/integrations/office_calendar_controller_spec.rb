# frozen_string_literal: true
require 'spec_helper'

describe Integrations::OfficeCalendarController do
	include TicketHelper
	include GroupHelper
	include WorkspacesHelper

  setup :activate_authlogic

	before(:each) do
	  	log_in(@agent)
	  	@portal = @account.main_portal
  	end

	describe "#GET new" do
		before(:each) do
			allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_create).and_return(:true)
			allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_update).and_return(:true)
			allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_delete).and_return(:true)
		end
	  	it "renders new office calendar integration configuration page" do
	  		get :new
	  		response.should render_template "integrations/office_calendar/office_calendar_settings"
	  		response.body.should =~ /install/
	  	end

	  	it "renders application index page when there is no key in redis" do
        allow_any_instance_of(User).to(receive(:privileged_workspaces_cache).and_return([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]))
	  		allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_create).and_return(:true)
				@office365_app = FactoryBot.build(
                                            :installed_application,
                                            application_id: Integrations::Application.find_by(name: 'office365').id,
                                            account_id: @account.id,
                                            configs: { inputs: office365_config_params }
    		                                  )
    		@office365_app.save
	  		get :new
	  		should redirect_to integrations_applications_url
	  		flash[:error] =~ /Error in enabling the integration./
	  		@office365_app.destroy
	  	end
    end

  	describe "office_calendar integration actions (update, edit)" do
  		before(:each) do
			allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_create).and_return(:true)
			allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_update).and_return(:true)
			allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_delete).and_return(:true)
		end
  		before do
  			allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_create).and_return(:true)
  			@office365_app = FactoryBot.build(
                                            :installed_application,
                                            application_id: Integrations::Application.find_by(name: 'office365').id,
                                            account_id: @account.id,
                                            configs: { inputs: office365_config_params }
                                          )
    		@office365_app.save
  		end

	  	it "renders edit office_calendar configuration page" do
	  		get :edit
	  		response.should render_template "integrations/office_calendar/office_calendar_settings"
	  		response.body.should =~ /update/
	  	end

	  	it "#PUT update office_calendar" do
        allow_any_instance_of(User).to(receive(:privileged_workspaces_cache).and_return([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]))
        put :update, params: { "configs" => office365_config_params }
        response.should redirect_to integrations_applications_url
        msg = I18n.t('flash.application.update.success')
        flash[:notice] =~ /#{msg}/
        @office365_app.reload
	  	end

  		it "#PUT update office_calendar fails to update" do
        allow_any_instance_of(User).to(receive(:privileged_workspaces_cache).and_return([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]))
				allow_any_instance_of(Integrations::InstalledApplication).to receive(:save!).and_raise('Exception')
				put :update, params: { "configs" => office365_config_params }
  		  response.should redirect_to integrations_applications_url
  		  flash[:error].should eql I18n.t('flash.application.update.error')
  		end
  	end

	describe '#POST install' do
		before(:each) do
			allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_create).and_return(:true)
			allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_update).and_return(:true)
			allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_delete).and_return(:true)
		end
	  	it "should install office calendar" do
        allow_any_instance_of(User).to(receive(:privileged_workspaces_cache).and_return([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]))
        redis_key.set_key
        post :install, params: { "configs" => office365_config_params }
        response.should redirect_to integrations_applications_url
        flash = I18n.t(:'flash.application.install.success')
        @account.installed_app_data(:office365).should_not be_nil
        request.flash[:notice].should eql "#{flash}"
	  	end

	  	it "should fail to install office_calendar" do
        allow_any_instance_of(User).to(receive(:privileged_workspaces_cache).and_return([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]))
	  		post :install, params: { "configs" => office365_config_params }
	  		response.should redirect_to integrations_applications_url
	  		flash = I18n.t('flash.application.install.error')
	  	end
	end

	describe 'meeting_timings schedule_meeting fetch_meeting' do
		before(:each) do
			allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_create).and_return(:true)
			allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_update).and_return(:true)
			allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_delete).and_return(:true)
			@account.add_feature(:msp_plugin)
   			@test_ticket = create_ticket({ status: 2 }, create_group(@account, {name: "Tickets"}))
  			@office365_app = FactoryBot.build(
                                            :installed_application,
                                            application_id: Integrations::Application.find_by(name: 'office365').id,
                                            account_id: @account.id,
                                            configs: { inputs: office365_config_params }
                                          )
    		@office365_app.save
    		Integrations::UserCredential.add_or_update(@office365_app, @agent.id, user_config_params)
	  	end

		describe '#GET meeting_timings' do
			before(:each) do
				allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_create).and_return(:true)
				allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_update).and_return(:true)
				allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_delete).and_return(:true)
			end
			it "should fetch meeting timings" do
				allow_any_instance_of(IntegrationServices::Services::OfficeCalendar::OperationsResource).to receive(:meeting_timings).and_return(:true)
				date_format = @account.dateformat_type :datepicker_full_date
				allow(ApplicationHelper).to receive(:msp_enabled?).and_return(true)
				get :meeting_timings, params: { ticket_id: @test_ticket.id, requester: "kbos@freshdesk365.onmicrosoft.com" }
				JSON.parse(response.body)["error"].should eql false
			end

			it "should fetch meeting timings in non msp mode" do
				allow_any_instance_of(IntegrationServices::Services::OfficeCalendar::OperationsResource).to receive(:meeting_timings).and_return(:true)
				@account.dateformat_type :datepicker_full_date
				allow(ApplicationHelper).to receive(:msp_enabled?).and_return(false)
				get :meeting_timings, params: { ticket_id: @test_ticket.id, requester: 'kbos@freshdesk365.onmicrosoft.com' }
				JSON.parse(response.body)["error"].should eql false
			end

			it "should render json with error message when error occurs" do
				allow_any_instance_of(IntegrationServices::Services::OfficeCalendarService).to receive(:receive).with('meeting_timings').and_return({error: true})
				get :meeting_timings, params: { ticket_id: @test_ticket.id, requester: "kbos@freshdesk365.onmicrosoft.com" }
				JSON.parse(response.body)["error"].should eql true
			end

			it "should render error message when user credential is nil" do
				@agent.user_credentials.find_by(installed_application_id: @office365_app.id).destroy
				get :meeting_timings, params: { ticket_id: @test_ticket.id, requester: "kbos@freshdesk365.onmicrosoft.com", format: 'json' }
				response_json = JSON.parse(response.body)
				response_json["error"].should eql true
				response_json["error_message"] = I18n.t("integrations.office365.message.user_credential_missing")
			end
		end

		describe '#POST schedule_meeting' do
			before(:each) do
				allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_create).and_return(:true)
				allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_update).and_return(:true)
				allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_delete).and_return(:true)
			end
			it "should schedule a meeting when allow_schedule_meeting is enabled" do
				res = { id: '1' }
				stub_request(:post, 'https://graph.microsoft.com/v1.0/me/events').to_return(body: res.to_json, headers: { content_type: 'application/json' }, status: 201)
				post :schedule_meeting, params: { requester: 'kbos@freshdesk365.onmicrosoft.com', start_time: 'Mon, 28 Nov, 2016 09:00:00', end_time: 'Mon, 28 Nov, 2016 09:30:00', ticket_id: @test_ticket.id }
				JSON.parse(response.body)["error"].should eql false
				integrated_resource = @test_ticket.integrated_resources.find_by(installed_application_id: @office365_app.id)
				integrated_resource.should_not be_nil
				integrated_resource.destroy
			end

			it "should not schedule a meeting when allow_schedule_meeting is disabled" do
				@office365_app[:configs][:inputs]['allow_schedule_meeting'] = false
				@office365_app.save!
				res = { id: '1' }
				stub_request(:post, 'https://graph.microsoft.com/v1.0/me/events').to_return(body: res.to_json, headers: { content_type: 'application/json' }, status: 201)
				post :schedule_meeting, params: { requester: 'kbos@freshdesk365.onmicrosoft.com', start_time: 'Mon, 28 Nov, 2016 09:00:00', end_time: 'Mon, 28 Nov, 2016 09:30:00', ticket_id: @test_ticket.id }
				expect(response.status).to eq(403)
			end

			it 'should schedule meeting when attendees are passed' do
				res = { id: '1' }
				stub_request(:post, 'https://graph.microsoft.com/v1.0/me/events').to_return(body: res.to_json, headers: { content_type: 'application/json' }, status: 201)
				post :schedule_meeting, params: { requester: 'kbos@freshdesk365.onmicrosoft.com', start_time: 'Mon, 28 Nov, 2016 09:00:00', end_time: 'Mon, 28 Nov, 2016 09:30:00', ticket_id: @test_ticket.id, attendee: 'andrea@freshservice.com', reminder: '5' }
				JSON.parse(response.body)['error'].should eql false
				integrated_resource = @test_ticket.integrated_resources.find_by(installed_application_id: @office365_app.id)
				integrated_resource.should_not be_nil
				integrated_resource.destroy
			end

			it 'should throw access denied when the agent is not having access to ticket' do
				res = { id: '1' }
				allow_any_instance_of(Workspace).to receive(:incident_enabled?).and_return(true)
				allow_any_instance_of(Account).to receive(:incident_enabled?).and_return(true)
				unaccessible_workspace = create_workspace({name: 'Hidden Workspace'})
				unaccessible_ticket = create_ticket({ status: 2, workspace_id: unaccessible_workspace.id }, create_group(@account, {name: "Unaccessible Group"}))
				stub_request(:post, 'https://graph.microsoft.com/v1.0/me/events').to_return(body: res.to_json, headers: { content_type: 'application/json' }, status: 201)
				post :schedule_meeting, params: { requester: 'kbos@freshdesk365.onmicrosoft.com', start_time: 'Mon, 28 Nov, 2016 09:00:00', end_time: 'Mon, 28 Nov, 2016 09:30:00', ticket_id: unaccessible_ticket.id, attendee: 'andrea@freshservice.com', reminder: '5' }
				expect(response.status).to eq(403)
			ensure
				unaccessible_workspace&.destroy
				unaccessible_ticket&.destroy
			end

			it 'should throw 404 when the ticket id is not found' do
				res = { id: '1' }
				stub_request(:post, 'https://graph.microsoft.com/v1.0/me/events').to_return(body: res.to_json, headers: { content_type: 'application/json' }, status: 201)
				post :schedule_meeting, params: { requester: 'kbos@freshdesk365.onmicrosoft.com', start_time: 'Mon, 28 Nov, 2016 09:00:00', end_time: 'Mon, 28 Nov, 2016 09:30:00', ticket_id: 1234567890, attendee: 'andrea@freshservice.com', reminder: '5' }
				expect(response.status).to eq(404)
			end

			it "should render error message" do
				allow_any_instance_of(IntegrationServices::Services::OfficeCalendarService).to receive(:receive).with('create').and_return({error: true})
				post :schedule_meeting, params: { requester: "kbos@freshdesk365.onmicrosoft.com", start_time: "Mon, 28 Nov, 2016 09:00:00", end_time: "Mon, 28 Nov, 2016 09:30:00", ticket_id: @test_ticket.id }
				JSON.parse(response.body)["error"].should eql true
			end
		end

		describe '#GET fetch_meeting' do
			before(:each) do
				allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_create).and_return(:true)
				allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_update).and_return(:true)
				allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_delete).and_return(:true)
			end

			before(:each) do
	    		@resource = @test_ticket.integrated_resources.build({installed_application_id: @office365_app.id})
	    		@resource.save
	  		end

			it "should fetch meeting when meeting is not completed" do
				allow_any_instance_of(IntegrationServices::Services::OfficeCalendarService).to receive(:receive).with('fetch_meeting').and_return({error: false, meeting: { 'end' => { 'dateTime' => (Time.zone.now + 30.minutes).to_s}}})
			   get :fetch_meeting, params: { integrated_resource_id: @resource.id }
			   response_json = JSON.parse(response.body)
			   response_json["error"].should eql false
			   response_json["completed"].should eql false
			end

			it "should throw error message" do
				allow_any_instance_of(IntegrationServices::Services::OfficeCalendarService).to receive(:receive).with('fetch_meeting').and_return({error: true})
				get :fetch_meeting, params: { integrated_resource_id: @resource.id }
				JSON.parse(response.body)["error"].should eql true
			end

			it "should delete the resource if the meeting is completed" do
				allow_any_instance_of(IntegrationServices::Services::OfficeCalendarService).to receive(:receive).with('fetch_meeting').and_return({error: false, meeting: { 'end' => { 'dateTime' => (Time.zone.now - 30.minutes).to_s}}})
			   get :fetch_meeting, params: { integrated_resource_id: @resource.id }
			   response_json = JSON.parse(response.body)
			   response_json["error"].should eql false
			   response_json["completed"].should eql true
			   @test_ticket.integrated_resources.find_by(installed_application_id: @office365_app.id).should be_nil
			end
		end

		after(:each) do
			allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_delete).and_return(:true)
			@account.disable_msp
		end
	end

	def office365_config_params
		params = {
			"allow_task" => "1",
  		"allow_changes" => "1",
			"allow_project_task" => "1",
  		"cab_meetings" => "1",
  		"allow_problems" => "1",
			"allow_releases" => "1",
  		"allow_tickets" => "1",
  		"allow_schedule_meeting" => "1",
			"use_wlm_dates" => "0"
		}
		params
	end

  	def redis_key
	  	key_options = { account_id: @account.id, provider: 'office365', user_id: @agent.id}
		key_spec = Redis::KeySpec.new(Redis::RedisKeys::SSO_AUTH_REDIRECT_OAUTH, key_options)
		Redis::KeyValueStore.new(key_spec, user_config_params.to_json, {group: :integration, expire: 3600})
 	end

 	def user_config_params
 		config_params = {	      
			'app_name' => 'office365',
			'refresh_token' => 'dummytoken',
			'oauth_token' => 'dummytoken'
	    }
 	end
end
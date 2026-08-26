require 'spec_helper'

RSpec.describe Itil::EmailNotificationsController do
	include WorkspacesHelper
	include Itil::ChangeHelper
	include UsersTestHelper
	include Itil::EmailNotificationsHelper
	include WorkspaceHelper
	include RolesHelper
	include TicketHelper
	include ContactFieldsHelper

	setup :activate_authlogic

	before(:each) { log_in(@agent) }

	before_all do
		@id = @account.email_notifications.find_by(notification_type: EmailNotification::NEW_TICKET).id
		@test_notification = @account.email_notifications.find_by(notification_type: "1")
	end

	def email_notification_esm_scope
	  @workspace = create_workspaces
	  test_role = @account.roles.find_by(name: 'Account Admin')
	  email_notification = Itil::EmailNotification.find_by(notification_type: EmailNotification::NEW_TICKET)
	  email_notification.workspace_id = @workspace.display_id
	  email_notification.save
	  ws_info = {
		workspace_info: [
		  { workspace_id: @workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: test_role.id }] }
		]
	  }
	  agent = add_test_esm_agent(@account, ws_info)
	  @agent = agent
	  log_in(agent)
	end

	describe "GET #index" do
		it 'renders index page' do
			get :index
			response.should render_template "itil/email_notifications/index"
			response.body.should =~ /#{I18n.t('email_notifications.title')}/
		end

		it 'renders index page and validate api key enablement notification' do
			get :index
			response.should render_template "itil/email_notifications/index"
			response.body.should =~ /#{I18n.t('email_notifications.title')}/
			response.body.should =~ /#{I18n.t('itil.ticket.agent_api_key_enabled')}/
			response.body.should =~ /#{I18n.t('itil.ticket.agent_api_key_disabled')}/
    end

    it 'renders index page with journeys enabled' do
      @account.add_feature(:journeys)
      get :index
      response.should render_template "itil/email_notifications/index"
      response.body.should =~ /#{I18n.t('email_notifications.title')}/
      response.body.should =~ /#{I18n.t('itil.email_notifications.tabs.journeys')}/
      @account.remove_feature(:journeys)
    end
	end

	describe "GET #edit" do
		it 'renders edit page' do
			get :edit, params: { :type => "requester_template",:notification_type => "ticket", :id => @id }
			response.should render_template "itil/email_notifications/edit"
		end

		it 'should edit an requester email_notification' do
			@sample_subject = Faker::Lorem.words(number: 10).join(' ')
			@sample_message = Faker::Lorem.paragraphs(number: 2).join(' ')
			get :edit, params: { id: @test_notification.id, type: 'requester_template', notification_type: 'ticket' }
			response.body.should =~ /Requester Notification/
			put :update, params: { id: @test_notification.id, requester: '1', itil_email_notification: { requester_subject_template: @sample_subject,
			requester_template: @sample_message }, notification_type: 'ticket' }
			@test_notification.reload
			@test_notification.requester_subject_template.should eql @sample_subject
			@test_notification.requester_template.should eql @sample_message
		end

		it 'should not edit an requester email_notification' do
			user_field_group1 = UserFieldGroup.create!(label: 'test fg 1', visibility: UserFieldGroup::visibilities[:specific_admins], view_access_role_ids: [], edit_access_role_ids: [])
    	ContactField.find_by(name: 'description').update(user_field_group_id: user_field_group1.id)
			@sample_subject = Faker::Lorem.words(number: 10).join(' ')
			@sample_message = Faker::Lorem.paragraphs(number: 2).join(' ')
			get :edit, params: { id: @test_notification.id, type: 'requester_template', notification_type: 'ticket' }
			response.body.should =~ /Requester Notification/
			put :update, params: { id: @test_notification.id, requester: '1', itil_email_notification: { requester_subject_template: '{{ticket.requester.name}}{{ticket.requester.description}}',
			requester_template: @sample_message }, notification_type: 'ticket' }
			expect(JSON.parse(response.body)['success']).to be_eql(false)
		end

		it 'should not edit an requester email_notification' do
			user_field_group1 = UserFieldGroup.create!(label: 'test fg 1', visibility: UserFieldGroup::visibilities[:specific_admins], view_access_role_ids: [], edit_access_role_ids: [])
    	ContactField.find_by(name: 'description').update(user_field_group_id: user_field_group1.id)
			@sample_subject = Faker::Lorem.words(number: 10).join(' ')
			@sample_message = Faker::Lorem.paragraphs(number: 2).join(' ')
			get :edit, params: { id: @test_notification.id, type: 'requester_template', notification_type: 'ticket' }
			response.body.should =~ /Requester Notification/
			put :update, params: { id: @test_notification.id, requester: '1', itil_email_notification: { requester_subject_template: @sample_message,
			requester_template: '{{ticket.requester.name}}{{ticket.requester.description}}' }, notification_type: 'ticket' }
			expect(JSON.parse(response.body)['success']).to be_eql(false)
		end

		it 'should not edit an requester email_notification' do
			user_field_group1 = UserFieldGroup.create!(label: 'test fg 1', visibility: UserFieldGroup::visibilities[:specific_admins], view_access_role_ids: [], edit_access_role_ids: [])
    	ContactField.find_by(name: 'description').update(user_field_group_id: user_field_group1.id)
			@sample_subject = Faker::Lorem.words(number: 10).join(' ')
			@sample_message = Faker::Lorem.paragraphs(number: 2).join(' ')
			get :edit, params: { id: @test_notification.id, type: 'requester_template', notification_type: 'ticket' }
			response.body.should =~ /Requester Notification/
			put :update, params: { id: @test_notification.id, requester: '1', itil_email_notification: { requester_subject_template: '{{ticket.requester.name}}{{ticket.requester.description}}',
			requester_template: '{{ticket.requester.name}}{{ticket.requester.description}}' }, notification_type: 'ticket' }
			expect(JSON.parse(response.body)['success']).to be_eql(false)
		end

		it 'should edit an agent email_notification' do
			@sample_subject = Faker::Lorem.words(number: 10).join(' ')
			@sample_message = Faker::Lorem.paragraphs(number: 2).join(' ')
			get :edit, params: { id: @id, type: 'agent_template', notification_type: 'ticket' }
			response.body.should =~ /Agent Notification/
			put :update, params: { id: @test_notification.id, agent: '1', itil_email_notification: { agent_subject_template: @sample_subject,
				agent_template: @sample_message
			}, notification_type: 'ticket'}
			@test_notification.reload
			@test_notification.agent_subject_template.should eql @sample_subject
			@test_notification.agent_template.should eql @sample_message
		end

		it 'should validate subject in edit without manage_restricted_field_group_placeholders priv' do
			test_notification = @account.email_notifications.find_by(notification_type: EmailNotification::NEW_TICKET)
			admin_role1 = create_role({ name: 'Admin role 1', role_type: Role::ROLE_TYPES[:admin] })
			admin_role2 = create_role({ name: 'Admin role 2', role_type: Role::ROLE_TYPES[:admin] })
			field_group = create_user_field_group(UserFieldGroup::visibilities[:specific_admins], admin_role1, admin_role2)
			text_field = create_contact_field(cf_params({ field_type: 'custom_text', label: 'test field', user_field_group_id: field_group.id }))
			test_notification.update_columns(agent_subject_template: "email to grouo {{ticket.requester.#{text_field.name}}}")
			test_notification.reload
			get :edit, params: { id: test_notification.id, type: 'agent_template', notification_type: 'ticket' }
			response.body.should =~ /Agent Notification/
			parsed_html = Nokogiri::HTML(response.body)
	    warning_element = parsed_html.at_css('div.banner-content')
	    expect(warning_element.text.strip).to eq(I18n.t('js_translations.user_field_groups.banner.private_fields_access_warning'))
    ensure
	    field_group.destroy
		end

		it 'should validate body in edit without manage_restricted_field_group_placeholders priv' do
			test_notification = @account.email_notifications.find_by(notification_type: EmailNotification::NEW_TICKET)
			admin_role1 = create_role({ name: 'Admin role 1', role_type: Role::ROLE_TYPES[:admin] })
			admin_role2 = create_role({ name: 'Admin role 2', role_type: Role::ROLE_TYPES[:admin] })
			field_group = create_user_field_group(UserFieldGroup::visibilities[:specific_admins], admin_role1, admin_role2)
			text_field = create_contact_field(cf_params({ field_type: 'custom_text', label: 'test field', user_field_group_id: field_group.id }))
			test_notification.update_columns(agent_template: "email to grouo {{ticket.requester.#{text_field.name}}}")
			test_notification.reload
			get :edit, params: { id: test_notification.id, type: 'agent_template', notification_type: 'ticket' }
			response.body.should =~ /Agent Notification/
			parsed_html = Nokogiri::HTML(response.body)
	    warning_element = parsed_html.at_css('div.banner-content')
	    expect(warning_element.text.strip).to eq(I18n.t('js_translations.user_field_groups.banner.private_fields_access_warning'))
    ensure
	    field_group.destroy
		end

		it 'should validate edit with manage_restricted_field_group_placeholders priv' do
			default_admin_role = @account.roles.find_by(name: 'Account Admin')
			it_supervisor_role = @account.roles.find_by(name: 'IT Supervisor')
			admin_role1 = create_role({ name: 'Admin role 1', role_type: Role::ROLE_TYPES[:admin], privilege_list: [:manage_restricted_field_group_placeholders] })
			admin_role2 = create_role({ name: 'Admin role 2', role_type: Role::ROLE_TYPES[:admin] })
			primary_ws = Workspace.primary_workspace.make_current
			ws_info = {
			  workspace_info: [
			    { workspace_id: primary_ws.display_id, observer_of: [], member_of: [], roles: [{ role_id: admin_role1.id }, { role_id: default_admin_role.id }, { role_id: it_supervisor_role.id }] }
			  ]
			}
			agent = add_test_esm_agent(@account, ws_info)
			log_in(agent)
			field_group = create_user_field_group(UserFieldGroup::visibilities[:specific_admins], admin_role1, admin_role2)
			text_field = create_contact_field(cf_params({ field_type: 'custom_text', label: 'test field', user_field_group_id: field_group.id }))
			expected_message = "Some of the fields you've chosen are restricted and may not be displayed to users without the required permissions."
			sample_message = Faker::Lorem.paragraphs(number: 2).join(' ')
			put :update, params: { id: @test_notification.id, agent: '1', itil_email_notification: { agent_subject_template: "email to grouo {{ticket.requester.#{text_field.name}}}",
				agent_template: sample_message
			}, notification_type: 'ticket'}
			get :edit, params: { id: @test_notification.id, type: 'agent_template', notification_type: 'ticket' }
			response.body.should =~ /Agent Notification/
			parsed_html = Nokogiri::HTML(response.body)
	    warning_element = parsed_html.at_css('div.banner-content')
	    expect(warning_element.text.strip).to eq(expected_message)
    ensure
	    field_group.destroy
		end

		it 'should edit an replay email_notification' do
			@test_notification = @account.email_notifications.find_by(notification_type: EmailNotification::DEFAULT_REPLY_TEMPLATE)
			get :edit, params: { id: @test_notification.id, type: 'reply_template', notification_type: 'ticket' }
			response.status.should eql(200)
		end

		it 'should edit an task email_notification without private fields' do
			@test_notification = @account.email_notifications.find_by(notification_type: EmailNotification::TASK_ASSIGNED_TO_AGENT)
			get :edit, params: { id: @test_notification.id, type: 'agent_template', notification_type: 'task' }
			response.status.should eql(200)
		end

		it 'should edit an task email_notification with private fields' do
			inaccessible_field_group = UserFieldGroup.create!(label: 'inaccessible private group', visibility: UserFieldGroup::visibilities[:specific_admins], view_access_role_ids: [], edit_access_role_ids: [])
			private_custom_field = create_contact_field(cf_params(type: 'text', field_type: 'custom_text', label: 'agents_inaccessible_field', editable_in_signup: 'true', user_field_group_id: inaccessible_field_group.id))
			@test_notification = @account.email_notifications.find_by(notification_type: EmailNotification::TASK_ASSIGNED_TO_AGENT)
			get :edit, params: { id: @test_notification.id, type: 'agent_template', notification_type: 'task' }
			response.status.should eql(200)
	    ensure
	    	private_custom_field.destroy
	    	inaccessible_field_group.destroy
		end

		it 'should edit an task email_notification without private fields' do
			@test_notification = @account.email_notifications.find_by(notification_type: EmailNotification::TASK_ASSIGNED_TO_AGENT)
			get :edit, params: { id: @test_notification.id, type: 'agent_template', notification_type: 'task' }
			response.status.should eql(200)
		end

		it 'should edit an task email_notification with private fields' do
			inaccessible_field_group = UserFieldGroup.create!(label: 'inaccessible private group', visibility: UserFieldGroup::visibilities[:specific_admins], view_access_role_ids: [], edit_access_role_ids: [])
			private_custom_field = create_contact_field(cf_params(type: 'text', field_type: 'custom_text', label: 'agents_inaccessible_field', editable_in_signup: 'true', user_field_group_id: inaccessible_field_group.id))
			@test_notification = @account.email_notifications.find_by(notification_type: EmailNotification::TASK_ASSIGNED_TO_AGENT)
			get :edit, params: { id: @test_notification.id, type: 'agent_template', notification_type: 'task' }
			response.status.should eql(200)
	    ensure
	    	private_custom_field.destroy
	    	inaccessible_field_group.destroy
		end

		it 'should edit an cc_notifications' do
			@test_notification = @account.email_notifications.find_by(notification_type: EmailNotification::NEW_TICKET_CC)
			get :edit, params: { id: @test_notification.id, type: 'cc_notifications', notification_type: 'ticket' }
			response.status.should eql(200)
		end

		it 'should edit an workspace_notifications' do
			notification = @account.email_notifications.find_by(notification_type: Itil::EmailNotificationConstants::AGENT_REMOVED_FROM_WORKSPACE)
			allow(Workspace).to(receive(:multi_workspace_mode?).and_return(true))
			@account.workspaces.find_by(display_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID).make_current
			get :edit, params: { type: 'agent_template', workspace_id: Workspace.current.display_id , id: notification.id, notification_type: 'ticket' }
			response.status.should eql(200)
		end

		it 'should not edit an agent email_notification with hr_data_management_config enabled' do
			user_field_group1 = UserFieldGroup.create!(label: 'test fg 1', visibility: UserFieldGroup::visibilities[:specific_admins], view_access_role_ids: [], edit_access_role_ids: [])
    	ContactField.find_by(name: 'description').update(user_field_group_id: user_field_group1.id)
			@sample_subject = Faker::Lorem.words(number: 10).join(' ')
			@sample_message = Faker::Lorem.paragraphs(number: 2).join(' ')
			get :edit, params: { id: @id, type: 'agent_template', notification_type: 'ticket' }
			response.body.should =~ /Agent Notification/
			put :update, params: { id: @test_notification.id, agent: '1', itil_email_notification: { agent_subject_template: '{{ticket.requester.name}}{{ticket.requester.description}}',
				agent_template: @sample_message
			}, notification_type: 'ticket'}
			expect(JSON.parse(response.body)['success']).to be_eql(false)
		end

		it 'should not edit an agent email_notification' do
			user_field_group1 = UserFieldGroup.create!(label: 'test fg 1', visibility: UserFieldGroup::visibilities[:specific_admins], view_access_role_ids: [], edit_access_role_ids: [])
    	ContactField.find_by(name: 'description').update(user_field_group_id: user_field_group1.id)
			@sample_subject = Faker::Lorem.words(number: 10).join(' ')
			@sample_message = Faker::Lorem.paragraphs(number: 2).join(' ')
			get :edit, params: { id: @id, type: 'agent_template', notification_type: 'ticket' }
			response.body.should =~ /Agent Notification/
			put :update, params: { id: @test_notification.id, agent: '1', itil_email_notification: { agent_subject_template: '{{ticket.requester.name}}{{ticket.requester.description}}',
				agent_template: '{{ticket.requester.name}}{{ticket.requester.description}}'
			}, notification_type: 'ticket'}
			expect(JSON.parse(response.body)['success']).to be_eql(false)
		end

		it 'should not edit an agent email_notification' do
			user_field_group1 = UserFieldGroup.create!(label: 'test fg 1', visibility: UserFieldGroup::visibilities[:specific_admins], view_access_role_ids: [], edit_access_role_ids: [])
    	ContactField.find_by(name: 'description').update(user_field_group_id: user_field_group1.id)
			@sample_subject = Faker::Lorem.words(number: 10).join(' ')
			@sample_message = Faker::Lorem.paragraphs(number: 2).join(' ')
			get :edit, params: { id: @id, type: 'agent_template', notification_type: 'ticket' }
			response.body.should =~ /Agent Notification/
			put :update, params: { id: @test_notification.id, agent: '1', itil_email_notification: { agent_subject_template: @sample_subject,
				agent_template: '{{ticket.requester.name}}{{ticket.requester.description}}'
			}, notification_type: 'ticket'}
			expect(JSON.parse(response.body)['success']).to be_eql(false)
		end

		it "should edit an replay email_notification" do
			@test_notification = @account.email_notifications.find_by(notification_type: '15')
			@sample_subject = Faker::Lorem.words(number: 10).join(" ")
			@sample_message = Faker::Lorem.paragraphs(number: 2).join(" ")
			get :edit, params: { id: @test_notification.id, type: 'reply_template', notification_type: 'ticket' }
			response.body.should =~ /Agent Reply Template/
			put :update, params: { id: @test_notification.id, requester: '1', itil_email_notification: { requester_subject_template: @sample_subject,
			requester_template: @sample_message }, notification_type: 'ticket' }
			@test_notification.reload
			@test_notification.requester_subject_template.should eql @sample_subject
			@test_notification.requester_template.should eql @sample_message
		end

		it 'redirects to index on error' do
			allow_any_instance_of(Itil::EmailNotification).to receive(:send).and_return(nil)
			get :edit, params: { :type => "requester_template",:notification_type => "ticket", :id => @id }
			response.should redirect_to "/ws/2/admin/email_notifications"
			flash[:error].should eql "This notification does not exist"
		end
	end

	describe 'oncall incident created email notification' do
		it 'should include the incident created email notification' do
			post :module_notification, params: { notification_type: 'oncall_scheduling' }
			expect(response.body).to include("div class='sloading loading-small loading-block' id='loader_box")
		end
	end

  describe 'PUT #update' do
    it 'updates the template' do
      test_notification = @account.email_notifications.find_by(notification_type: '15')
      sample_subject = Faker::Lorem.words(number: 10).join(" ")
      sample_message = Faker::Lorem.paragraphs(number: 2).join(" ")
      put :update, params: { id: test_notification.id, requester: '1', itil_email_notification: { requester_subject_template: sample_subject, requester_template: sample_message }, notification_type: 'ticket' }
      response.status.should eql(200)
      flash[:notice].should eql I18n.t(:'flash.email_notifications.update.success')
      @account.email_notifications.find_by(id: test_notification.id).requester_subject_template.should eql sample_subject
    end

		it "error on update" do
			allow_any_instance_of(Account).to receive(:old_sandbox?).and_return(true)
            initial_requester_subject_template = @account.email_notifications.find_by(id: @id).requester_subject_template
			allow_any_instance_of(Itil::EmailNotification).to receive(:update).and_return(false)
			put :update, params: { :itil_email_notification => {:requester_subject_template => "hello", :requester_template => "hi"}, :id =>@id }
			response.status.should eql(200)
			flash[:notice].should eql I18n.t(:'flash.email_notifications.update.failure')
			@account.email_notifications.find_by(id: @id).requester_subject_template.should eql(initial_requester_subject_template)
		end

		it "unverified user should not udpate email notification" do
			begin
				allow_any_instance_of(Account).to receive(:old_sandbox?).and_return(true)
				make_user_unverified
				put :update, params: { itil_email_notification: {requester_subject_template: "unverified user template", requester_template: "hello"}, id:@id }
				response.status.should eql(200)
				@account.email_notifications.find(@id).requester_subject_template.should_not eql "unverified user template"
			ensure
				make_user_verified
			end
		end

		it 'updates reminder interval for journey notification' do
      allow_any_instance_of(Account).to(receive(:journeys_enabled?).and_return(true))
			reminder_notification = @account.email_notifications.find_by(notification_type: Itil::EmailNotificationConstants::JRN_TASK_REMINDER)
			put :update, params: {
				id: reminder_notification.id,
				agent: '1',
				itil_email_notification: {
					agent_subject_template: reminder_notification.agent_subject_template,
					agent_template: reminder_notification.agent_template
				},
				notification_type: 'journey',
				interval: 12
			}
			expect(response.status).to(eq(200))
			expect(@account.email_notifications.find_by(id: reminder_notification.id).options['reminder'].to_i).to(eq(12))
		end
	end

	describe "PUT #toggle" do
		it "success" do
			put :toggle, params: { :id => @id, :email_notification => {:requester_notification => true} }
			response.body.should =~ /success/
		end

		it "failure" do
			allow_any_instance_of(Itil::EmailNotification).to receive(:update).and_return(false)
			put :toggle, params: { :id => @id, :email_notification => {:requester_notification =>true} }
			response.body.should =~ /failure/
		end
	end

	describe "POST #module_notification" do
		it 'renders module_notification' do
			post :module_notification, params: { :notification_type => "release" }
			response.should render_template "itil/email_notifications/_email_notification_content"
			response.request.filtered_parameters.key?("notification_type") && response.request.filtered_parameters["notification_type"].should=~ /release/
    end

    it 'renders module_notification for journeys' do
      allow_any_instance_of(Account).to(receive(:journeys_enabled?)).and_return(true)
      post :module_notification, params: { notification_type: 'journey' }
      response.should render_template "itil/email_notifications/_email_notification_content"
      response.request.filtered_parameters.key?("notification_type") && response.request.filtered_parameters["notification_type"].include?('journey')
      response.body.should =~ /#{I18n.t('itil.email_notifications.initiator_notification')}/
      response.body.should =~ /#{I18n.t('itil.email_notifications.journey_request_owner_notification')}/
      response.body.should =~ /#{I18n.t('itil.email_notifications.stakeholder_notification')}/
      @account.remove_feature(:journeys)
		end
	end

	describe 'updates_agent' do
		it 'Should update the agents in email notification' do
		  email_notification_esm_scope
		  notification = @account.email_notifications.find_by(id: @id)
		  allow(controller).to receive(:load_email_notification) { controller.instance_variable_set(:@email_notification, notification) }
		  request.env["HTTP_REFERER"] = "/ws/#{@workspace.display_id}/admin/email_notifications/#{@id}/update_agents"
		  put :update_agents, params: { email_notification_agents: { notifyagents_data: "{\"#{@id}\": [\"#{@agent.id}\"]}" }, id: @id }
		  response.should redirect_to "/ws/#{@workspace.display_id}/admin/email_notifications/#{@id}/update_agents"
		  expect(@account.email_notifications.find_by(id: @id).reload.agent_ids).to include(@agent.id)
		ensure
		  @workspace.destroy
		end

		it 'Should not update the agents in email notification' do
		  email_notification_esm_scope
		  notification = @account.email_notifications.find_by(id: @id)
		  allow(controller).to receive(:load_email_notification) { controller.instance_variable_set(:@email_notification, notification) }
		  ticket_closed_notification = @account.email_notifications.find_by(notification_type: EmailNotification::TICKET_CLOSED)
		  skip 'Account has no TICKET_CLOSED email notification' unless ticket_closed_notification
		  id = ticket_closed_notification.id
		  request.env["HTTP_REFERER"] = "/ws/#{@workspace.display_id}/admin/email_notifications/#{@id}/update_agents"
		  put :update_agents, params: { email_notification_agents: { notifyagents_data: "{\"#{id}\": [\"#{@agent.id}\"]}" }, id: @id }
		  response.should redirect_to "/ws/#{@workspace.display_id}/admin/email_notifications/#{@id}/update_agents"
		  expect(@account.email_notifications.find_by(id: id).reload.agents.find_by(id: @agent.id)).to be_nil
		ensure
		  @workspace.destroy
		end
	end

	describe "dynamic notifications" do
		it "should outdate requester translations" do
			@sample_subject = Faker::Lorem.words(number: 10).join(" ")
			@sample_message = Faker::Lorem.paragraphs(number: 2).join(" ")

			@test_notification.dynamic_notification_templates.create( :language =>"5",
											:category =>"2", :active =>"true", :email_notification_id =>"3",
											:subject=> "new spanish subject", :description=>"new spanish subject", :outdated=>"0")
			put :update, params: { id: @test_notification.id, requester: "1", notification_type: "ticket", outdated: "yes",
				itil_email_notification: {requester_subject_template: @sample_subject, requester_template: @sample_message} }
			@test_notification.reload
			@test_notification.dynamic_notification_templates.reload
			@test_notification.dynamic_notification_templates.find_by(language: "5").outdated.should eql true
		end

		it "should outdate agent translations" do
			@sample_subject = Faker::Lorem.words(number: 10).join(" ")
			@sample_message = Faker::Lorem.paragraphs(number: 2).join(" ")

			@test_notification.dynamic_notification_templates.create( :language =>"6",
											:category =>"1", :active =>"true", :email_notification_id =>"3",
											:subject=> "new finnish subject", :description=>"new finnish subject", :outdated=>"0")
			put :update, params: { id: @test_notification.id, agent: "1", notification_type: "ticket", outdated: "yes",
				itil_email_notification: {agent_subject_template: @sample_subject, agent_template: @sample_message} }
			@test_notification.reload
			@test_notification.dynamic_notification_templates.reload
			@test_notification.dynamic_notification_templates.find_by(language: "6").outdated.should eql true
		end
	end

	describe 'error page when feature not included' do
		before do
			@account.remove_feature(:contract)
			@account.remove_feature(:itil_modules)
			@account.reload
		end

		it 'renders error page when no contract' do
			post :module_notification, params: { :notification_type => "contract" }
			response.should render_template "errors/non_covered_feature"
		end

		it 'renders error page when no itil_modules' do
			post :module_notification, params: { :notification_type => "problem" }
			response.should render_template "errors/non_covered_feature"
		end
  end

	describe 'ESM enabled account' do
		before do

			@account.technicians.each do |user|
				user.user_roles.each do |user_role|
					RoleAssignmentService::Update.new(user_role_obj: user_role, user_role_params: {workspace_id: @account.workspaces.primary_workspace.display_id}).call
				end
				user.workspace_privileges.create(workspace_id: @account.workspaces.primary_workspace.display_id)
			end

			allow_any_instance_of(Workspace::Path::WebPath).to receive(:matches?).and_return(true)
			@account.workspaces.primary_workspace.make_current
      @esm_notification = @account.email_notifications.find_by(notification_type: EmailNotification::NEW_TICKET)
			@esm_test_notification = @account.email_notifications.find_by(notification_type: EmailNotification::DEFAULT_REPLY_TEMPLATE)
			@esm_notification.workspace_id = Workspace.current.display_id
			@esm_test_notification.workspace_id = Workspace.current.display_id
			@esm_notification.save!
			@esm_test_notification.save!
		end

		it 'renders index page' do
			get :index, params: { workspace_id: @account.workspaces.primary_workspace.display_id }
			response.should render_template "itil/email_notifications/index"
			response.body.should =~ /#{I18n.t('email_notifications.title')}/
		end

		it 'renders edit page' do
			notification = @account.email_notifications.find_by(notification_type: Itil::EmailNotificationConstants::TASK_ASSIGNED_TO_AGENT)
			@account.workspaces.primary_workspace.make_current
			notification.workspace_id = Workspace.current.display_id
			notification.save!
			get :edit, params: { type: 'agent_template', workspace_id: Workspace.current.display_id , notification_type: 'task', id: notification.id }
			response.should render_template "itil/email_notifications/edit"
    end

		it "updates the template" do
			allow_any_instance_of(Account).to receive(:old_sandbox?).and_return(true)
			put :update, params: { workspace_id: @account.workspaces.primary_workspace.display_id, itil_email_notification: { requester_subject_template: 'hello', requester_template: 'hello' }, id: @esm_notification }
			response.status.should eql(200)
			flash[:notice].should eql I18n.t(:'flash.email_notifications.update.success')
			@account.email_notifications.find_by(id: @esm_notification).requester_subject_template.should eql 'hello'
		end

		it 'updates agent reply template with quoted text feature' do
			begin
				allow_any_instance_of(Account).to receive(:old_sandbox?).and_return(true)
				Workspace.current.update_preferences(:remove_quoted_text, false)
				reply_template_id = @esm_test_notification.id
				put :update, params: { workspace_id: @account.workspaces.primary_workspace.display_id, itil_email_notification: { requester_subject_template: 'hi', requester_template: 'hello' }, account: { quoted_text: '0' }, id: reply_template_id }
				response.status.should eql(200)
				Workspace.current.remove_quoted_text?.should eql true
			ensure
				Workspace.current.update_preferences(:remove_quoted_text, false)
			end
		end

		it 'should not render edit page for workspace delete email' do
			notification = @account.email_notifications.find_by(notification_type: Itil::EmailNotificationConstants::WORKSPACE_DELETED)
			allow(Workspace).to(receive(:multi_workspace_mode?).and_return(true))
			@account.workspaces.find_by(display_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID).make_current
			get :edit, params: { type: 'workspace_notifications', workspace_id: Workspace.current.display_id , id: notification.id }
			expect(response).not_to be_successful
			get :edit, params: { type: 'workspace_type', workspace_id: Workspace.current.display_id , id: notification.id }
			expect(response).not_to be_successful
		end
	end

	describe 'change sla email notification' do

		it 'should not render change completion sla_violation whan change sla policy is not enabled' do
			allow_any_instance_of(Account).to receive(:change_sla_policy_enabled?).and_return(false)
			post :module_notification, params: { notification_type: "change" }
			expect(response.body).to_not include('Completion SLA Notification')
		end

		describe 'change sla enabled' do

			before(:each) do
				@user = add_test_agent
				allow_any_instance_of(Account).to receive(:change_sla_policy_enabled?).and_return(true)
			end

			it 'should contain due by hrs in the body' do
				test_change = create_change
				due_by_hrs = Time.zone.now.strftime('%I:%M %p')
    			allow_any_instance_of(::Change::ChangeDrop).to receive(:due_by_hrs).and_return(due_by_hrs)
				e_notification = @account.email_notifications.find_by(notification_type: EmailNotification::CHANGE_COMPLETION_SLA_VIOLATION)
				agent_template = e_notification.get_agent_template(@user)
				mail_body = Liquid::TemplateWrapper.parse(agent_template.last).render(MobileFooterUrlEmailNotifications.construct_mobile_url({
				                'change' => test_change}, e_notification.notification_type))
				expect(mail_body).to include(due_by_hrs)
			end

			it 'should contain due by time if placeholder is added in the body' do
				test_change = create_change
				due_by_time = Time.zone.now
    			allow_any_instance_of(::Change::ChangeDrop).to receive(:due_by_time).and_return(due_by_time)
				e_notification = @account.email_notifications.find_by(notification_type: EmailNotification::CHANGE_COMPLETION_SLA_VIOLATION)
				agent_template = e_notification.get_agent_template(@user).last + 'due_by_time : {{change.due_by_time}}'
				mail_body = Liquid::TemplateWrapper.parse(agent_template).render(MobileFooterUrlEmailNotifications.construct_mobile_url({
				                'change' => test_change}, e_notification.notification_type))
				expect(mail_body).to include(due_by_time.strftime('%Y-%m-%d %H:%M:%S %z'))
			end

			it 'should render change completion sla_violation whan change sla policy is enabled' do
				post :module_notification, params: { notification_type: 'change' }
				expect(response.body).to include('Completion SLA Notification')
			end

			it 'should edit an change sla email notification' do
				id = @account.email_notifications.find_by(notification_type: EmailNotification::CHANGE_COMPLETION_SLA_VIOLATION).id
				get :edit, params: { id: id, type:'agent_template', notification_type: 'change' }
				expect(response.body).to include('{{escalation_time}}')
			end
		end

		context '#problem_sla_email_notification' do
			before do
				allow_any_instance_of(Account).to receive(:problem_sla_policy_enabled?).and_return(true)
			end
			it 'should render problem completion sla_violation when problem sla policy is enabled' do
				post :module_notification, params: { notification_type: 'problem' }
				expect(response.body).to include('Completion SLA Notification')
			end

			it 'should not render problem completion sla_violation when problem sla policy is not enabled' do
				allow_any_instance_of(Account).to receive(:problem_sla_policy_enabled?).and_return(false)
				post :module_notification, params: { notification_type: 'problem' }
				expect(response.body).to_not include('Completion SLA Notification')
			end

			it 'should edit an problem sla email notification' do
				id = @account.email_notifications.find_by(notification_type: EmailNotification::PROBLEM_COMPLETION_SLA_VIOLATION).id
				get :edit, params: { id: id, type: 'agent_template', notification_type: 'problem' }
				expect(response.body).to include('{{escalation_time}}')
			end
		end
	end

	describe 'parallel_approval placeholders' do
		before do
			allow_any_instance_of(Account).to receive(:parallel_approvals?).and_return(true)
		end

		it 'should include approval placeholders in ticket approval notification', testID: '61734176' do
			id = @account.email_notifications.find_by(notification_type: Itil::EmailNotificationConstants::SERVICE_REQUEST_APPROVAL).id
			get :edit, params: { id: id, type:'agent_template', notification_type: 'ticket' }
			expect(response.body).to include('approval_group_name')
			expect(response.body).to include('approval_group_status')
		end

		it 'should include approval placeholders in CAB approval notification', testID: '61734214' do
			id = @account.email_notifications.find_by(notification_type: Itil::EmailNotificationConstants::CAB_MEMBER_NOTIFICATION).id
			get :edit, params: { id: id, type:'agent_template', notification_type: 'change' }
			expect(response.body).to include('approval_group_name')
			expect(response.body).to include('approval_group_status')
		end
	end

	describe 'status page email notification' do
		before do
			@account.features.status_page.create
		end

		after do
			@account.features.status_page.destroy
		end

		let(:incident_template) { Workspace.current.email_notifications.find_or_create_by(notification_type: EmailNotification::STATUS_PAGE_NEW_INCIDENT_PUBLISHED) }
		let(:maintenance_template) { Workspace.current.email_notifications.find_or_create_by(notification_type: EmailNotification::STATUS_PAGE_MAINTENANCE_SCHEDULED) }

		it 'should render requester notifications' do
			post :module_notification, params: { notification_type: 'status_page' }
			expect(response.body).to include('Subscriber and Requester Notifications')
		end

		it 'should render agent notifications' do
			post :module_notification, params: { notification_type: 'status_page' }
			expect(response.body).to include('Agent Notification')
		end

		describe '#requester_template' do
			it 'renders incident edit page' do
				get :edit, params: { type: 'requester_template', notification_type: 'status_page', id: incident_template.id, workspace_id: Workspace.current.display_id  }
				expect(response.body).to include('Notify when a new incident is published')
			end

			it 'renders maintenance edit page' do
				get :edit, params: { type: 'requester_template', notification_type: 'status_page', id: maintenance_template.id, workspace_id: Workspace.current.display_id  }
				expect(response.body).to include('Notify when a maintenance is scheduled')
			end
		end

		describe '#agent_template' do
			it 'renders incident edit page' do
				get :edit, params: { type: 'agent_template', notification_type: 'status_page', id: incident_template.id, workspace_id: Workspace.current.display_id  }
				expect(response.body).to include('Notify when a new incident is published')
			end

			it 'renders maintenance edit page' do
				get :edit, params: { type: 'agent_template', notification_type: 'status_page', id: maintenance_template.id, workspace_id: Workspace.current.display_id  }
				expect(response.body).to include('Notify when a maintenance is scheduled')
			end
		end
  end

	describe 'Task status and Dependency update notification' do

		before(:each) do
			@user = add_test_agent
		end

		it 'should render task dependency notification for release when release ember is enabled' do
			post :module_notification, params: { notification_type: 'release' }
			response.body.should =~ /Task Dependency Setting Update/
		end

		it 'should render task dependency notification for ticket' do
			post :module_notification, params: { notification_type: 'ticket' }
			response.body.should =~ /Task Dependency Setting Update/
		end

		it 'should render task dependency notification for problem' do
			post :module_notification, params: { notification_type: 'problem' }
			response.body.should =~ /Task Dependency Setting Update/
		end

		it 'should render task dependency notification for change' do
			post :module_notification, params: { notification_type: 'change' }
			response.body.should =~ /Task Dependency Setting Update/
		end

		it 'should include stack_rank placeholder in task placeholders' do
			placeholder_object = Object.new.extend(Itil::EmailNotificationsHelper)
			result = placeholder_object.safe_send(:task_place_holders)
			expect(result[:task_fields]).to include(['{{task.stack_rank}}', I18n.t('itil.email_notifications.placeholders.task.stack_rank'), I18n.t('itil.email_notifications.tooltips.task.stack_rank'), 'task_stack_rank'])
		end

		it 'should include client fields placeholders when MSP account', account_mode: :msp do
			placeholder_object = Object.new.extend(Itil::EmailNotificationsHelper)
			result = placeholder_object.safe_send(:task_place_holders)
			expect(result[:client_fields]).to be_present
		end
	end

	describe 'MSP account ticket module', account_mode: :msp do
		let(:workspace) { create_workspaces }

		before do
			data = {
				notification_type: EmailNotification::NEW_TICKET,
			 account_id: @account.id, requester_notification: true,
			 agent_notification: false, agent_template: 'test', workspace_id: workspace.display_id,
			 requester_template: 'test', requester_subject_template: 'Ticket Received - {{ticket.subject}} {{ticket.id}}',
			 agent_subject_template: "New ticket has been created - {{ticket.subject}}"
			}
			Itil::EmailNotification.create(data)
		end

		it 'should return the ticket module notification for msp account - global level' do
			post :module_notification, params: { notification_type: 'ticket', workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID }
			response.status.should eql(200)
			expect(assigns(:agent_notifications)).not_to be_nil
			expect(assigns(:user_notifications)).not_to be_nil
			expect(assigns(:workspace_notifications)).not_to be_nil
		end

		it 'should return the ticket module notification for msp account - client level - non overridden notifications' do
			post :module_notification, params: { notification_type: 'ticket', workspace_id: workspace.display_id }
			response.status.should eql(200)
			expect(assigns(:agent_notifications)).to be_nil
			user_notifs = assigns(:user_notifications)
			expect(assigns(:ws_specific_email_notifications)).to be_falsey
			expect(user_notifs).not_to be_nil
			expect(user_notifs.detect { |e| e.notification_type == EmailNotification::USER_ACTIVATION }).to be_nil
			expect(user_notifs.last.workspace_id).to be Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
		end

		it 'should return the ticket module notification for msp account - client level - non overridden user notifications' do
			post :module_notification, params: { notification_type: 'user', workspace_id: workspace.display_id }
			response.status.should eql(200)
			user_notifs = assigns(:user_notifications)
			expect(user_notifs).not_to be_nil
			expect(user_notifs.last.workspace_id).to be Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
		end

		it 'should return the ticket module notification for msp account - client level - overridden notifications' do
			workspace.update_preferences(:ws_specific_email_notifications, true)
			@account.clear_workspaces_from_cache
			post :module_notification, params: { notification_type: 'ticket', workspace_id: workspace.display_id }
			response.status.should eql(200)
			expect(assigns(:agent_notifications)).to be_nil
			expect(assigns(:ws_specific_email_notifications)).to be_truthy
			user_notifs = assigns(:user_notifications)
			expect(user_notifs).not_to be_nil
			notif_data = user_notifs.last
			expect(notif_data.workspace_id).to be workspace.display_id
			expect(notif_data.notification_type).to be EmailNotification::NEW_TICKET
			expect(notif_data.requester_template).to eq('test')
		end
	end

	describe 'Email Notifications index' do
		let(:workspace) { create_workspaces }

		context 'ITSM accounts' do
			it 'should render the ticket notifications' do
				post :module_notification, params: { notification_type: 'ticket', workspace_id: workspace.display_id}
				expect(assigns(:notification_type)).to eq('ticket')
				user_notifs = assigns(:user_notifications)
				expect(user_notifs).not_to be_nil
			end
			it 'should render global ticket notifications' do
				post :module_notification, params: { notification_type: 'dummy', workspace_id: workspace.display_id }
				expect(assigns(:notification_type)).to eq('ticket')
				expect(assigns(:unknown_moduletype)).to be_truthy
				user_notifs = assigns(:user_notifications)
				expect(user_notifs).not_to be_nil
			end
		end

		context 'MSP accounts', account_mode: :msp do
			it 'should render the users tab' do
				post :module_notification, params: { notification_type: 'dummy', workspace_id: workspace.display_id }
				response.status.should eql(200)
				expect(assigns(:unknown_moduletype)).to be_truthy
				expect(assigns(:notification_type)).to eq('user')
				user_notifs = assigns(:user_notifications)
				expect(user_notifs).not_to be_nil
			end

			it 'should render ticket notifications ' do
				post :module_notification, params: { notification_type: 'ticket', workspace_id: workspace.display_id }
				response.status.should eql(200)
				expect(assigns(:notification_type)).to eq('ticket')
				user_notifs = assigns(:user_notifications)
				notification_types = user_notifs.map(&:notification_type)
				expect(notification_types.include?(EmailNotification::NEW_TICKET)).to be_truthy
			end

			it 'should render user notifications when notification is nil' do
				post :module_notification, params: { notification_type: nil, workspace_id: workspace.display_id }
				response.status.should eql(200)
				expect(assigns(:notification_type)).to eq('user')
				user_notifs = assigns(:user_notifications)
				expect(user_notifs).not_to be_nil
			end
		end
	end
end

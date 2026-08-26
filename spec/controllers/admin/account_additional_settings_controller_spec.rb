require 'spec_helper'

describe Admin::AccountAdditionalSettingsController do
	include EmailNotificationTemplateHelper
	setup :activate_authlogic

	before(:each) do
		login_admin
	end

	it "should display automatic Bcc email form" do
		post :assign_bcc_email
		response.body.should =~ /Bcc address/
		expect(response).to be_successful
	end

	it "should update the account_additional_settings" do
		test_email = Faker::Internet.email
		put :update, params: {
			account_additional_settings: { bcc_email: test_email }
		}
		@account.reload
		@account.account_additional_settings.bcc_email.should eql(test_email)
		flash[:notice].should eql "Successfully updated Bcc email"
		response.should redirect_to workspaces_admin_email_configs_path(Workspace.primary_workspace)
	end

	it "should update multiple bcc emails in account_additional settings" do
		test_email = Faker::Internet.email << "," << Faker::Internet.email
		put :update, params: {
			account_additional_settings: { "bcc_email": test_email }
		}
		@account.reload
		@account.account_additional_settings.bcc_email.should eql(test_email)
		flash[:notice].should eql "Successfully updated Bcc email"
		response.should redirect_to workspaces_admin_email_configs_path(Workspace.primary_workspace)
	end

	it "should not update multiple bcc emails in account_additional settings if invalid email id provided" do
		test_email = Faker::Internet.email << ",sample;" << Faker::Internet.email
		put :update, params: {
			account_additional_settings: { "bcc_email": test_email }
		}
		@account.reload
		@account.account_additional_settings.bcc_email.should_not eql(test_email)
		flash[:notice].should eql "Failed to update Bcc email"
		response.should redirect_to workspaces_admin_email_configs_path(Workspace.primary_workspace)
	end

	it "should update the font settings in account_additional_settings" do
    request.env["HTTP_ACCEPT"] = "application/javascript"
		put :update_font, params: {
			"font-family" => 'times new roman, serif'
		}
		@account.reload
		@email_template = @account.account_additional_settings.email_template_settings
		@email_template["font-family"].should be_eql('times new roman, serif')
		response.should render_template("itil/email_notifications/_fontsettings")
	end

	it "should sanitize the font and update the font settings in account_additional_settings" do
		request.env['HTTP_ACCEPT'] = 'application/javascript'
		put :update_font, params: { 'font-family' => "times new roman, serif</script/--!><svg/onload=alert(document['domain']);>" }
		@account.reload
		@email_template = @account.account_additional_settings.email_template_settings
		@email_template['font-family'].should be_eql('times new roman, serif')
		response.should render_template('itil/email_notifications/_fontsettings')
	end

	it "should throw error in account_additional_settings if font is intercepted" do
		font_family = @account.account_additional_settings.email_template_settings['font-family']
		request.env['HTTP_ACCEPT'] = 'application/javascript'
		put :update_font, params: { 'font-family' => "<<a>/script/--!><<a>svg/onload=alert(document['domain']);>" }
		@account.reload
		@email_template = @account.account_additional_settings.email_template_settings
		@email_template['font-family'].should be_eql(font_family)
	end

	it "should not update the account_additional_settings without emailId" do
		text = Faker::Name.name
		put :update, params: {
			account_additional_settings: { bcc_email: text }
		}
		@account.reload
		@account.account_additional_settings.bcc_email.should_not eql(text)
		flash[:notice].should eql "Failed to update Bcc email"
		response.should redirect_to workspaces_admin_email_configs_path(Workspace.primary_workspace)
	end
	
	it 'should able to add the BCC email from global mailbox settings', account_mode: :msp do
		global_ws = @account.workspaces.find_by(display_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
		test_emails = Faker::Internet.email << "," << Faker::Internet.email
		put :update, params: {
			workspace: { bcc_email: test_emails },
			workspace_id: global_ws.display_id
		}
		global_ws.reload
		expect(flash[:notice]).to eq(I18n.t('bcc_email_updated_success_msg'))
		expect(global_ws.bcc_email).to eq(test_emails)
		expect(response).to redirect_to workspaces_admin_email_configs_path(global_ws.display_id)
	end

	context "For Dynamic Content feature" do
		before_all do
			@account.features.dynamic_content.create unless @account.features?(:dynamic_content)
			@template_eng = create_dynamic_notification_template({:language => :en, :email_notification_id => 3})
			@template_ca = create_dynamic_notification_template({:language => :ca, :email_notification_id => 2})
			@account.account_additional_settings.update({:supported_languages => ["en", "tr"]})
		end
		
		before(:each) do
			@account.reload
		end
	
		it "should add or remove the support languages" do
			changed_languages = ["fi","cs","ca"]
			put :update, params: {
				account_additional_settings: { supported_languages: ["fi", "cs", "ca"] }
			}
			@account.reload
			@account.account_additional_settings.supported_languages.should eql(changed_languages)
			@account.dynamic_notification_templates.find_by(language: @template_eng.language).should be nil
			@account.dynamic_notification_templates.find_by(language: @template_ca.language).active.should be true
			
      expect(response).to redirect_to workspaces_admin_email_configs_path(Workspace.primary_workspace)
		end
	end

	context "privacy check for analytics" do

		before(:each) do
			#calling clear cache explicitly, because account additional settings cache was not reflecting the changes
			@account.clear_account_additional_settings_from_cache
		end

		it "admin should not be able to toggle analytics when admin without manage_account privilege performs operation" do
			only_admin_role = @account.roles.find_by(name: SpecConstants::ACCOUNT_ADMIN)
  		only_admin_tog_analytics_agent = add_agent(@account, { name: "1#{Faker::Name.name}",
                                            				 	 email: 'tog_analytics_only_admin@yopmail.com',
                                            				   ticket_permission: 1,
                                            				   role_ids: ["#{only_admin_role.id}"] })
			log_in(only_admin_tog_analytics_agent)
			put :toggle_analytics
			analytics = @account.analytics_disabled?
			expect(analytics).to eq(false)
		end

		it "opting out of analytics" do
			put :toggle_analytics
			analytics = @account.analytics_disabled?
			analytics.should be_eql(true)
		end

		it "opting in for analytics" do
			put :toggle_analytics # opting out
			analytics = Account.current.analytics_disabled?
			analytics.should be_eql(true)
			put :toggle_analytics # opting in
			analytics = Account.current.analytics_disabled?
			analytics.should be_eql(false)
		end
	end

	it "should send demo requested email" do
		@account.clear_account_additional_settings_from_cache
		post :demo_email
		@account.demo_request?.should be_eql(true)
		@account.toggle_demo_request!
	end

end
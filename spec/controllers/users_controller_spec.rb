require 'spec_helper'
require(Rails.root.join('components/software/spec/helpers/software/applications_test_helper.rb'))
require(Rails.root.join('components/software/spec/helpers/software/application_users_test_helper.rb'))

describe UsersController do
  include AttachmentHelper
  include S3Helper
  include RolesHelper
  include(Software::ApplicationsTestHelper)
  include(Software::ApplicationUsersTestHelper)
	include AgentsHelper
	include UsersProfileHelper

	setup :activate_authlogic

	before do
		stub_attachment_virus_check
		@user = add_new_user(@account)
		@user_agent = add_test_agent(@account, {role: @account.roles.find_by(name: 'Admin')&.id})
		@new_user = FactoryBot.build(:user,
			avatar_attributes: { content: fixture_file_upload('image4kb.png', 'image/png') },
			name: "user with profile image",
			email: Faker::Internet.email,
			time_zone: "Chennai",
			delta: 1,
			deleted: 0,
			blocked: 0,
			customer_id: nil,
			user_role: nil,
			language: "en"
		)
		@new_user.skip_user_activation_email = true
	    @new_user.save
	    @department1 = @account.departments.first
	    @department1.department_domains.create({name: "freshservice.com"})
	    @department2 = @account.departments.second
	    @department2.department_domains.create({name: "freshworks.com"})
	end

	before(:each) do
		login_admin
		stub_s3_writes
	end

	it "should list all users" do
		get :index
		expect(response.body).to match("redirected")
	end

	it "should redirect to new user" do
		get :new
		expect(response.body).to match("redirected")
	end

	it "should call me action" do
		get :me

		account_data = {
    	:account_id => assigns(:current_user).account_id, 
    	:user_id    => assigns(:current_user).id
    }.to_json

		enctyped_data = Base64.decode64(JSON.parse(response.body)["data"])
		aes = OpenSSL::Cipher.new('aes-256-cbc')
    aes.decrypt
    aes.key = Digest::SHA256.digest(ChromeExtensionConfig["key"]) 
    aes.iv  = ChromeExtensionConfig["iv"]
    decrypted_data = aes.update(enctyped_data) + aes.final
    expect(decrypted_data).to eql(account_data)
	end

	it "should create a new user" do
		test_email = Faker::Internet.email
		post :create, params: { :user => { :name => Faker::Name.name, :email => test_email , :time_zone => "Chennai", :language => "en" }}
		expect(@account.user_emails.user_for_email(test_email)).to be_an_instance_of(User)
	end

	it "should create a new user with department mapping" do
		test_email = "dept_map_#{SecureRandom.hex(8)}@freshservice.com"
		post :create, params: { user: { name: Faker::Name.name, email: test_email, time_zone: "Chennai", language: "en" } }
		expect(response).to redirect_to(users_url)
		user = @account.user_emails.user_for_email(test_email)
		expect(user).to be_an_instance_of(User)
		expect(@department1.department_users.where(user_id: user.id)).to exist
	end

	it "should edit a user" do
		get :edit, params: { :id => @user.id }
		expect(response.body).to match("redirected")
	end

	it "should get business rules details for user" do
		get :business_rules_user_details, params: { user_email: @user.email}
		assert_response(200)
	end

	it "should get business rules details for user" do
		get :business_rules_user_details, params: { user_email: @user.email}
		assert_response(200)
	end

	it "should update a user" do
		now = (Time.now.to_f*1000).to_i
		put :update,params: {:id => @user.id,
					 :user => { :name => "user with profile image #{now}", :email => @user.email , :time_zone => @user.time_zone, 
								:language => @user.language }
		}
		expect(flash[:notice]).to eql "The user has been updated."
		expect(@account.users.find_by_name("user with profile image #{now}")).to be_an_instance_of(User)
	end

	it "should update a user without enqueueing CollabUpdateWorker, when deprecated_team_huddle_flag is enabled " do
		allow_any_instance_of(Account).to receive(:deprecated_team_huddle?).and_return(true)
    	existing_job_count = CollabUpdatesWorker.jobs.count
		now = (Time.now.to_f * 1000).to_i
		Sidekiq::Testing.inline! do
			expect(SidekiqWorker).not_to receive(:enqueue).with(CollabUpdatesWorker, anything)
			put :update, params: {id: @user_agent.id,
						user: { name: "user with profile image #{now}", email: @user_agent.email , time_zone: @user_agent.time_zone,
									language: @user_agent.language }
			}
		end
		expect(flash[:notice]).to eql "The user has been updated."
		expect(@account.users.find_by(name: "user with profile image #{now}")).to be_an_instance_of(User)
		expect(CollabUpdatesWorker.jobs.count).to(eq(existing_job_count))
	end

	it "should not collab_agent_update_queue enqueue when deprecated_team_huddle_flag is enabled " do
		allow_any_instance_of(Account).to receive(:deprecated_team_huddle?).and_return(true)
		result = @user.send(:direct_sqs_push, nil, :collaboration)
		expect(result).to(eq(nil))
	end

	it "should  enqueue collab_agent_update_queue when deprecated_team_huddle_flag is not enabled " do
		allow_any_instance_of(Account).to receive(:deprecated_team_huddle?).and_return(false)
        expect($collab_agent_update_queue).to receive(:send_message).with(
          message_body: 'enqueued_collab worker',
          delay_seconds: 10
        )
		@user.send(:direct_sqs_push, 'enqueued_collab worker', :collaboration)
	end

	it "should update a user with department mapping - addition" do
		put :update,params: {id: @user.id,
					 user: { name: @user.name, 
			 						 user_emails_attributes: { "0": {"email":"#{@user.email}", "id":@user.primary_email.id, "primary_role":"true", "_destroy":"false"},
			 																		 	 "1": {"email":"#{Faker::Name.first_name}@freshworks.com", "primary_role":"0"}
																						}
				 					}
		}
		expect(flash[:notice]).to be_eql "The user has been updated."
		expect(@department2.department_users.where(user_id: @user.id)).to_not be_nil
	end

	it "should update a user with department mapping - deletion" do
		put :update, params: { id: @user.id,
                  user: { name: @user.name,
												 user_emails_attributes: { "0": {"email":"#{@user.email}", "id":@user.primary_email.id, "primary_role":"true", "_destroy":"false"},
																									 "1": {"email":"#{Faker::Name.first_name}@freshworks.com", "primary_role":"0"}
												 }
								 }
		}
		expect(flash[:notice]).to be_eql('The user has been updated.')

  # deletion cases starts here
		put :update,params: {id: @user.id,
					 user: { name: @user.name, 
			 						 user_emails_attributes: { "0": {"email":"#{@user.email}", "id":@user.primary_email.id, "primary_role":"true", "_destroy":"false"},
		 																				 "1": {"email":"#{Faker::Name.first_name}@freshworks.com", "primary_role":"0", "_destroy":"true"}
	 																					}
				 					}
		}
		expect(flash[:notice]).to be_eql "The user has been updated."
		expect(@department2.department_users.where(user_id: @user.id).size).to be_eql(1)
	end

	it "should view a user" do
		get :show, params: { :id => @user.id }
		expect(response).to redirect_to :controller => 'itil/requesters', 
                                :action => 'show', :id => @user.id
	end

	it "should view a user_agent" do
		get :show, params: { :id => @user_agent.id }
    expect(response).to redirect_to :controller => 'agents', 
                                :action => 'show', :id => @user_agent.agent.id
	end

	it "should display profile image" do
		expect(@new_user).to be_an_instance_of(User)
		get :profile_image, params: { :id => @new_user.id }
		expect(response.body).to match("redirected")
	end

	it "should redirect to login on profile_image_no_blank" do
		get :profile_image_no_blank, params: { id: @new_user.id }
    expect(response).to redirect_to "/support/login"
	end

	it "should assume_identity for a user" do
		get :assume_identity, params: { :id => @new_user.id }
		expect(flash[:info]).to eql I18n.t("assumed_identity_msg", user_name: @new_user.name)
		expect(response).to redirect_to "/"
	end

	it "should not assume_identity for a user" do
		user = add_test_agent(@account)
		log_in(user)
		get :assume_identity, params: { :id => user.id }
		expect(flash[:error]).to eql I18n.t("assuming_identity_not_allowed_msg")
		expect(response).to redirect_to "/"
	end

	it "should assume_identity for a user" do
		allow_any_instance_of(described_class).to receive(:is_allowed_to_assume?).and_return(true)
		allow_any_instance_of(AgentsHelper).to receive(:is_assumed_user?).and_return(true)
		Workspace.primary_workspace.make_current
    test_role = Account.current.roles.find_by(name: 'Account Admin')
    ws_info = {
      workspace_info: [
        { workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, role_type: 2  }] }
      ]
    }
    agent = add_agent(@account, ws_info)
    agent.make_current
		log_in(agent)
		allow_any_instance_of(AgentsHelper).to receive(:original_user_obj).and_return(agent)
		get :assume_identity, params: { id: @new_user.id }
		expect(flash[:info]).to eql I18n.t("assumed_identity_msg", user_name: @new_user.name)
		expect(response).to redirect_to "/"
		viewable_custom_fields_for_original_user = custom_fields
		expect(agent.viewable_custom_contact_fields.count).to eql(viewable_custom_fields_for_original_user.count)
	end

	it "should not assume_identity for a user when is_assumed_user? is false" do
		allow_any_instance_of(described_class).to receive(:is_allowed_to_assume?).and_return(true)
		allow_any_instance_of(AgentsHelper).to receive(:is_assumed_user?).and_return(false)
		Workspace.primary_workspace.make_current
    test_role = Account.current.roles.find_by(name: 'Account Admin')
    ws_info = {
      workspace_info: [
        { workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, role_type: 2  }] }
      ]
    }
    agent = add_agent(@account, ws_info)
    agent.make_current
		log_in(agent)
		allow_any_instance_of(AgentsHelper).to receive(:original_user_obj).and_return(@new_user)
		get :assume_identity, params: { id: @new_user.id }
		expect(flash[:info]).to eql I18n.t("assumed_identity_msg", user_name: @new_user.name)
		expect(response).to redirect_to "/"
		viewable_custom_fields_for_original_user = custom_fields
		expect(@new_user.viewable_custom_contact_fields.count).to eql(viewable_custom_fields_for_original_user.count)
	end

	it "should assume_identity for a user" do
		allow_any_instance_of(described_class).to receive(:is_allowed_to_assume?).and_return(true)
		allow_any_instance_of(AgentsHelper).to receive(:is_assumed_user?).and_return(true)
		Workspace.primary_workspace.make_current
    test_role = Account.current.roles.find_by(name: 'Account Admin')
    ws_info = {
      workspace_info: [
        { workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, role_type: 2  }] }
      ]
    }
    agent = add_agent(@account, ws_info)
    agent.make_current
		log_in(agent)
		allow_any_instance_of(AgentsHelper).to receive(:original_user_obj).and_return(agent)
		get :assume_identity, params: { id: @new_user.id }
		expect(flash[:info]).to eql I18n.t("assumed_identity_msg", user_name: @new_user.name)
		expect(response).to redirect_to "/"
		non_freshid_fields_for_original_user = non_freshid_fields
		expect(agent.viewable_non_freshid_fields.count).to eql(non_freshid_fields_for_original_user.count)
	end

	it "should not assume_identity for a user when is_assumed_user? is false" do
		allow_any_instance_of(described_class).to receive(:is_allowed_to_assume?).and_return(true)
		allow_any_instance_of(AgentsHelper).to receive(:is_assumed_user?).and_return(false)
		Workspace.primary_workspace.make_current
    test_role = Account.current.roles.find_by(name: 'Account Admin')
    ws_info = {
      workspace_info: [
        { workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, role_type: 2  }] }
      ]
    }
    agent = add_agent(@account, ws_info)
    agent.make_current
		log_in(agent)
		allow_any_instance_of(AgentsHelper).to receive(:original_user_obj).and_return(@new_user)
		get :assume_identity, params: { id: @new_user.id }
		expect(flash[:info]).to eql I18n.t("assumed_identity_msg", user_name: @new_user.name)
		expect(response).to redirect_to "/"
		non_freshid_fields_for_original_user = non_freshid_fields
		expect(@new_user.viewable_non_freshid_fields.count).to eql(non_freshid_fields_for_original_user.count)
	end

	it "should assume_identity for a user" do
		allow_any_instance_of(described_class).to receive(:is_allowed_to_assume?).and_return(true)
		allow_any_instance_of(AgentsHelper).to receive(:is_assumed_user?).and_return(true)
		Workspace.primary_workspace.make_current
    test_role = Account.current.roles.find_by(name: 'Account Admin')
    ws_info = {
      workspace_info: [
        { workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, role_type: 2  }] }
      ]
    }
    agent = add_agent(@account, ws_info)
    agent.make_current
		log_in(agent)
		allow_any_instance_of(AgentsHelper).to receive(:original_user_obj).and_return(agent)
		get :assume_identity, params: { id: @new_user.id }
		expect(flash[:info]).to eql I18n.t("assumed_identity_msg", user_name: @new_user.name)
		expect(response).to redirect_to "/"
		self_agent_custom_fields_for_original_user = self_agent_custom_fields
		expect(agent.agent_viewable_custom_fields.count).to eql(self_agent_custom_fields_for_original_user.count)
	end

	it "should not assume_identity for a user when is_assumed_user? is false" do
		allow_any_instance_of(described_class).to receive(:is_allowed_to_assume?).and_return(true)
		allow_any_instance_of(AgentsHelper).to receive(:is_assumed_user?).and_return(false)
		Workspace.primary_workspace.make_current
    test_role = Account.current.roles.find_by(name: 'Account Admin')
    ws_info = {
      workspace_info: [
        { workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, role_type: 2  }] }
      ]
    }
    agent = add_agent(@account, ws_info)
    agent.make_current
		log_in(agent)
		allow_any_instance_of(AgentsHelper).to receive(:original_user_obj).and_return(@new_user)
		get :assume_identity, params: { id: @new_user.id }
		expect(flash[:info]).to eql I18n.t("assumed_identity_msg", user_name: @new_user.name)
		expect(response).to redirect_to "/"
		self_agent_custom_fields_for_original_user = self_agent_custom_fields
		expect(@new_user.agent_viewable_custom_fields.count).to eql(self_agent_custom_fields_for_original_user.count)
	end

	it "should not revert_identity to original user" do
		get :revert_identity 
		expect(flash[:error]).to eql I18n.t("identity_reverted_error_msg")
		expect(response).to redirect_to '/'
	end

	it "should revert_identity to original user" do
		session[:original_user] = @user_agent.id
		assumed_user = add_test_agent(@account, {role: @account.roles.find_by(name: 'IT Agent')&.id})
    session[:assumed_user] = assumed_user.id
		get :revert_identity 
		expect(flash[:info]).to match("#{I18n.t("identity_reverted_msg")}")
		expect(response).to redirect_to '/'
	end

	it "should delete profile_image of a user" do
		put :delete_avatar, params: { :id => @new_user.id }
	    @new_user.reload
	    expect(@new_user.avatar).to eql nil
	    expect(response.body).to match("success")
	end

	it "should block the user" do
		@account.reload
		@account.disable_msp if @account.features_included?(:msp_plugin)
		user = add_new_user(@account)
		put :block, params: { :id => user.id } #TODO-RAILS3 change the same in views
		user.reload
		expect(user.deleted).to be true
		expect(flash[:notice]).to eql I18n.t("users_blocked_message", users: user.name)
	end

  it "profile_image_no_blank should redirect to login if user not logged in" do
    User.reset_current
    current_user_session = @account.user_sessions.find
    current_user_session&.destroy
    get :profile_image_no_blank, params: { id: @new_user.id }
    expect(response).to redirect_to "/support/login"
  end

  it "profile_image should redirect to login if user not logged in" do
    User.reset_current
    current_user_session = @account.user_sessions.find
    current_user_session&.destroy
    get :profile_image, params: { id: @new_user.id }
    expect(response).to redirect_to "/support/login"
  end

  it "should allow agent to assume a user with manage_canned_response privilege" do
    manage_canned_response_priv = { name: "Role_with_manage_canned_responses #{(Time.now.to_f * 1000).to_i}",
        privilege_list: %w(manage_canned_responses assume_agent_identity)}
	agent = add_test_agent(@account, {role: create_role(name: "role_#{SecureRandom.hex(6)}", privilege_list: %w[manage_canned_response_priv])&.id})
    get :assume_identity, params: { id: agent.id }
    expect(flash[:info]).to be_eql "You've assumed your identity as #{agent.name}."
  end

  it "should not allow agent to assume a user when other admin task privilege are present" do
		manage_agents_priv = { name: "Role_with_manage_agents #{(Time.now.to_f * 1000).to_i}",
        privilege_list: %w(view_admin manage_agents assume_agent_privileges)}
    role_manage_agents_priv = create_role(manage_agents_priv)
    agent = add_test_agent(@account, user_roles_attributes: [{"role_id": role_manage_agents_priv.id}])
    get :assume_identity, params: { id: agent.id }
    expect(flash[:error]).to be_eql "You are not allowed to assume this user."
	end

	context 'pre population user apis' do

		let!(:user1) { add_new_user(@account) }

		it 'should get user fields info for the current user' do
			get :my_info, params: {version: 'private', format: 'json', controller: 'users', id: User.current.id}
			expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
			json = JSON.parse(response.body)
			expect(json).to have_key('user')
		end

	it 'should throw access denied when user tries to fetch other user fields info' do
		get :my_info, params: {version: 'private', format: 'json', controller: 'users', id: user1.id}
		expect(response).to have_http_status(403) # Updated after v1_api_error_code flag cleanup - now returns 403 instead of 200
		json = JSON.parse(response.body)
		expect(json).to have_key('access_denied')
	end

	it 'should throw access denied when assumed user tries to fetch user fields info' do
		allow(@controller).to receive(:is_assumed_user?).and_return(true)
		get :my_info, params: {version: 'private', format: 'json', controller: 'users', id: user1.id}
		expect(response).to have_http_status(403) # Updated after v1_api_error_code flag cleanup - now returns 403 instead of 200
		json = JSON.parse(response.body)
		expect(json).to have_key('access_denied')
	end

		it 'should fetch pre population placeholders for the current user' do
			get :user_placeholders, params: {version: 'private', format: 'json', controller: 'users', id: User.current.id}
			expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
			json = JSON.parse(response.body)
			expect(json).to have_key('placeholders')
		end
	end
end

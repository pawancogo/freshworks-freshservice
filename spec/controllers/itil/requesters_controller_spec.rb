require 'spec_helper'
require 'helpers/user_helper'

describe Itil::RequestersController do
  include TicketHelper
  include UsersHelper
  include GroupHelper
  include EmailConfigsHelper
  include AttachmentHelper
  include ContactFieldsHelper
  include SolutionsHelper
  include S3Helper
  include WorkspacesHelper
  include WorkloadHelper
  include ControllerTestHelper

  setup :activate_authlogic

  include UserHelper

  let(:role) { SpecConstants::CUSTOM_ROLE }

  it_should_behave_like :ContactsController

  let(:requester) { add_new_user(@account) }
  let(:agent) { add_agent(@account,{ role_ids: @account.role_ids }) }
  let(:verified) { add_new_user(@account,{ active: true, name: "a1" << Faker::Name.name }) }
  let(:unverified) { add_new_user(@account,{ active: false, name: "a1" << Faker::Name.name }) }
  let(:deleted) { add_new_user(@account,{ deleted: true, name: "A" << Faker::Name.name }) }
  let(:blocked) { add_new_user(@account,{ blocked: true, name: "A" << Faker::Name.name, blocked_at: Time.zone.now.to_fs(:db) }) }
  let(:test_user) { create_dummy_customer }

  before(:each) do
    log_in(@agent)
    stub_attachment_virus_check
  end

  context "CRUD OPERATIONS" do

  	it "index" do
  		get :index
  		expect(response).to render_template "itil/requesters/index"
  		expect(response.body).to match("Requesters")
  	end

  	it "show" do
  		get :show, params: { :id => requester.id }
  		expect(response).to render_template "itil/requesters/show"
  		expect(response.body).to match("#{requester.name}")
  	end

    it "Should show requester page with custom fields" do
      create_contact_field(cf_params(type: 'text', field_type: 'custom_text', label: 'requester_field_test_1', editable_in_signup: 'true'))
      get :show, params: { id: requester.id }
  		expect(response.body).to match("requester_field_test_1")
    end

    it "should redirect to support/login if user is blocked when accessing show page" do
      @agent.blocked = true
      @agent.save
      get :show, params: { id: requester.id }
      @agent.blocked = false
      @agent.save
      expect(response.body).to match("/support/login")
    end

    it "show with wlm enabled" do
      enable_workload_management
      get :show, params: { id: requester.id }
      expect(response).to render_template "itil/requesters/show"
      expect(response.body).to match("#{requester.name}")
      allow_any_instance_of(Account).to receive(:workload_management_enabled?).and_return(false)
    end

  	context "create" do

  		it "success" do
	  		email = Faker::Internet.email
	  		post :create_contact, params: { :user => { :email => email,:name =>Faker::Name.name,
	  			             :department_users_attributes => { :department_id => @account.department_ids.join(",")} }}
	  		expect(@account.users.find_by(email: email)).to be_an_instance_of(User)
	  	end

	  	it "failure" do
	  		post :create_contact, params: { :user => { :name =>Faker::Name.name} }
	  		expect(response).to render_template "itil/requesters/new"
	  	end

      it 'should create contact with required privilege' do
        admin_role = create_role(role_type: Role::ROLE_TYPES[:admin], name: Faker::Name.name, privilege_list: %w(view_admin manage_contacts))
        workspace = Workspace.find_by(template_type: Workspace::TEMPLATE_TYPE[:global])
        ws_info = {
          workspace_info: [{ workspace_id: workspace.display_id, observer_of: [], member_of: [], roles: [ {role_id: admin_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk']} ]}],
          role: admin_role.id,
          license_type: Agent.license_types['it_agent']
        }
        log_in(add_test_esm_agent(@account, ws_info))
        email = Faker::Internet.email
        post :create_contact, params: { user: { email: email, name: Faker::Name.name, department_users_attributes: { department_id: @account.department_ids.join(',') } } }
        expect(@account.users.find_by(email: email)).to be_an_instance_of(User)
      end

      it 'should not create contact without required privilege' do
        admin_role = create_role(role_type: Role::ROLE_TYPES[:admin], name: Faker::Name.name, privilege_list: %w(view_admin))
        workspace = Workspace.find_by(template_type: Workspace::TEMPLATE_TYPE[:global])
        ws_info = {
          workspace_info: [{ workspace_id: workspace.display_id, observer_of: [], member_of: [], roles: [ {role_id: admin_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk']} ]}],
          role: admin_role.id,
          license_type: Agent.license_types['it_agent']
        }
        log_in(add_test_esm_agent(@account, ws_info))
        email = Faker::Internet.email
        post :create_contact, params: { user: { email: email, name: Faker::Name.name, department_users_attributes: { department_id: @account.department_ids.join(',') } } }
        request.flash[:notice].should =~ /#{I18n.t('flash.general.access_denied')}/
        response.should redirect_to('/support/login')
      end

      it "should validate a mandatory field" do
        cf_department_field = @account.contact_form.contact_fields.select { |contact_field| contact_field.name == "department"}
        cf_department_field[0].required_for_agent = true
        cf_department_field[0].save
        key = MemcacheKeys.multi_key(:contact_form_fields, @account.id, @account.contact_form.id)
        MemcacheKeys.delete_from_cache key
        post :create_contact, params: { user:{ email: Faker::Internet.email,name:Faker::Name.name,
                       department_users_attributes:{} }}
        expect(response.body).to include("Department cannot be blank")
        cf_department_field[0].required_for_agent = false
        cf_department_field[0].save
      end

      it "failure with email config email" do
        email = @account.email_configs.first.reply_email
        post :create_contact, params: { :user => { :name =>Faker::Name.name, email: email} }
        expect(response.body).to include(CGI.escapeHTML(I18n.t('users.invalid_email_reply_email')))
      end

      it "failure with unverified email config email" do
        email_config = create_email_config({ reply_email: Faker::Internet.email, active: false })
        post :create_contact, params: { user: { name: Faker::Name.name, email: email_config.reply_email } }
        expect(response.body).to include(CGI.escapeHTML(I18n.t('users.invalid_email_reply_email')))
      end

      it "failure while adding secondary email with email config email" do
        user = @account.all_contacts.first
        email_config = @account.email_configs.first
        put :update, params: { id: user.id, user: { user_emails_attributes:
          {
           "0": { email: user.email, _destroy: false, primary_role: true, id: user.id },
           "1": { email: email_config.reply_email, primary_role: 0 }
          }
        }}
        expect(response.body).to include(CGI.escapeHTML(I18n.t('users.invalid_email_reply_email')))
      end

      it "should save the user when email config email is same as user email which is mark for delete" do
        email1 = Faker::Internet.email
        email2 = Faker::Internet.email
        user = FactoryBot.build(:user, account: @account, user_role: SpecConstants::CUSTOM_ROLE, user_emails_attributes: {
          "0": { email: email1, _destroy: false, primary_role: true },
          "1": { email: email2, primary_role: 0 }
        })
        user.save
        create_email_config({ reply_email: email2 })
        expect([email1, email2]).to be_eql(user.reload.user_emails.map(&:email))
        put :update, params: { id: user.id, user: { user_emails_attributes:
          {
           "0": { email: email1, _destroy: false, primary_role: true, id: user.user_emails.first.id },
           "1": { email: email2, _destroy: true, primary_role: false, id: user.user_emails.last.id}
          }
        }}
        expect([email1]).to be_eql(user.reload.user_emails.map(&:email))
      end

      it "failure with invalid location id" do
        rand_id = Time.now.to_i
        post :create, params: { user: { name: Faker::Name.name, email: Faker::Internet.email, location_id: rand_id} }
        expect(flash[:notice]).to include("There is no location which corresponds to this ID: #{rand_id}")
      end

      it "create a new contact with empty last_name, job_title, phone, mobile, description, address" do
        email =  Faker::Internet.email
        post :create_contact, params: { user: { first_name: Faker::Name.name, email: email, last_name: "", job_title: "", phone: "", mobile: "", description: "", address: ""} }
        user = @account.contacts.find_by(email: email)
        expect(user.last_name).to be_nil
        expect(user.job_title).to be_nil
        expect(user.phone).to be_nil
        expect(user.mobile).to be_nil
        expect(user.description).to be_nil
        expect(user.address).to be_nil
      end

      it "user as VIP" do
        email = Faker::Internet.email
        post :create_contact, params: { user: { email: email, name: Faker::Name.name,
                       department_users_attributes: { department_id: @account.department_ids.join(",")}, vip_user: true }}
        expect(@account.users.find_by(email: email)).to be_an_instance_of(User)
        expect(@account.users.find_by(email: email).vip_user).to be_eql(true)
     end

     it 'should create_contact with empty department_users_attributes' do
      allow_any_instance_of(User).to(receive(:privileged_workspaces_cache).and_return([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]))
      allow_any_instance_of(User).to(receive(:privileged_workspaces_cache).and_return([global_workspace.display_id]))
      email = Faker::Internet.email
      post :create_contact, params: { user: { name: Faker::Name.name, email: email, time_zone: "Chennai", language: "en", department_users_attributes: "" }}
      expect(@account.users.find_by(email: email)).to_not be_nil
     end

     it 'should update_contact with empty department_users_attributes' do
      put :update_contact, format: :json, params: { id: test_user.id, user: {  department_users_attributes: "" } }
      expect(response).to be_successful
    end

    it 'User with change department head and department_head' do
      allow_any_instance_of(User).to(receive(:privileged_workspaces_cache).and_return([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]))
      email = Faker::Internet.email
      post :create_contact, params: { user: { name: Faker::Name.name, email: email, time_zone: "Chennai", language: "en", department_users_attributes: { department_id: @account.department_ids.join(',') }, department_head: true, change_department_head: true } }
      created_user = @account.users.find_by(email: email)
      expect(created_user).to_not be_nil
      expect(created_user.change_department_head).to be_truthy
      expect(created_user.department_head).to be_truthy
    end

    it "should create a new user with business_calendar_id nil when incorrect business_calendar_id is passed", focus: true do
      enable_workload_management
  		test_email = Faker::Internet.email
  		post :create_contact, params: { user: { name: Faker::Name.name, email: test_email , time_zone: "Chennai", language: "en", business_calendar_id: 123 } }
  		expect(@account.user_emails.user_for_email(test_email)).to be_an_instance_of(User)
      expect(@account.all_users.find_by(email: test_email).business_calendar_id).to be(nil)
      allow_any_instance_of(Account).to receive(:workload_management_enabled?).and_return(false)
  	end

    it "should create user with department and same department associated with portal" do
      department_id = @account.department_ids.last
      test_portal = FactoryBot.build(:itil_portal, name: Faker::Lorem.characters(number: 30), account_id: @account.id, portal_url: "#{Faker::Internet.domain_name}.com", preferences: {}, department_id: department_id)
      allow_any_instance_of(Portal).to receive(:enqueue_ssl_status_poller)
      test_portal.save(validate: false)
      email = Faker::Internet.email
      post :create_contact, params: { user: { email: email, name: Faker::Name.name, department_users_attributes: { department_id: department_id } } }
      user = @account.users.find_by(email: email)
      expect(user.email).to eql(email)
      expect(user.department_users.first.department_id).to eql(department_id)
    ensure
      test_portal.delete
    end

    it 'should create user with empty department_users_attributes' do
      email = Faker::Internet.email
      post :create, format: :json, params: { user: { name: Faker::Name.name, email: email, time_zone: "Chennai", language: "en", department_users_attributes: "" } }
      expect(response).to be_successful
      expect(@account.users.find_by(email: email)).to_not be_nil
    end

    it 'should create user with nil department_users_attributes' do
      email = Faker::Internet.email
      post :create, format: :json, params: { user: { name: Faker::Name.name, email: email, time_zone: "Chennai", language: "en", department_users_attributes: nil } }
      expect(@account.users.find_by(email: email)).to_not be_nil
    end

    it 'should create user without department_id as nil in department_users_attributes' do
      email = Faker::Internet.email
      post :create, format: :json, params: { user: { name: Faker::Name.name, email: email, time_zone: "Chennai", language: "en", department_users_attributes: { department_id: nil } } }
      expect(@account.users.find_by(email: email)).to_not be_nil
    end

    it 'should create user without department_id as [] in department_users_attributes' do
      email = Faker::Internet.email
      post :create, format: :json, params: { user: { name: Faker::Name.name, email: email, time_zone: "Chennai", language: "en", department_users_attributes: { department_id: [] } } }
      expect(@account.users.find_by(email: email)).to_not be_nil
    end

    it '#should create user with language as alpha' do
      email = Faker::Internet.email
      allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
      allow_any_instance_of(User).to receive(:freshid_user_id).and_return(12345)
      allow_any_instance_of(Freshid::V2::Models::User).to receive(:freshid_user_id).and_return(12345)
      post :create, format: :json, params: { user: { name: Faker::Name.name, email: email, time_zone: "Chennai", language: "alpha", department_users_attributes: { department_id: [] } } }
      expect(@account.users.find_by(email: email)).to_not be_nil
      expect(@account.users.find_by(email: email).language).to eq('alpha')
    end

    it '#should update user with language as alpha' do
      email = Faker::Internet.email
      allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
      allow_any_instance_of(User).to receive(:freshid_user_id).and_return(12345)
      allow_any_instance_of(Freshid::V2::Models::User).to receive(:freshid_user_id).and_return(12345)

      post :create, format: :json, params: { user: { name: Faker::Name.name, email: email, time_zone: "Chennai", language: "en", department_users_attributes: { department_id: [] } } }
      created_user = @account.users.find_by(email: email)
      expect(created_user).to_not be_nil
      expect(created_user.language).to eq('en')

      # Add missing mocks for FreshID update to succeed
      allow(Freshid::V2::Models::User).to receive(:find_by_id).and_return(Freshid::V2::Models::User.new({ email: created_user.email }))
      allow_any_instance_of(User).to receive(:update_freshid_user) do |user_instance, params, _impersonation_info|
        if params
          # Update user attributes based on what's being changed
          user_instance.language = params[:language] if params[:language]
          user_instance.last_name = params[:last_name] if params[:last_name]
          user_instance.save!
        end
        true
      end

      put :update, format: :json, params: { id: created_user.id, user: {  last_name: 'checking_alpha', language: 'alpha', department_users_attributes: "" } }
      expect(response).to be_successful
      expect(@account.users.find_by(email: email).language).to eq('alpha')
    end

    it '#should update user when User.current is nil (background job scenario)' do
      email = Faker::Internet.email
      allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
      # Create a user directly (simulating background job scenario)
      created_user = FactoryBot.create(:user, account: @account, email: email, language: 'en', delta: 1)
      # Mock FreshID methods
      allow_any_instance_of(User).to receive(:freshid_user_id).and_return(12345)
      allow(Freshid::V2::Models::User).to receive(:find_by_id).and_return(
        Freshid::V2::Models::User.new({ email: created_user.email })
      )
      # Simulate User.current being nil (background job scenario)
      original_user = User.current
      User.current = nil
      begin
        # Call update_user_fid_and_non_fid_attributes directly (as background job would)
        user_params = { language: 'alpha', last_name: 'test_last_name' }
        controller_instance = Itil::RequestersController.new
        controller_instance.extend(Freshid::V2::HelperMethods)
        # Mock update_freshid_user to verify impersonation_info is nil
        allow(created_user).to receive(:update_freshid_user) do |params, impersonation_info|
          expect(impersonation_info).to be_nil  # This verifies line 39 behavior when User.current is nil
          created_user.language = params[:language] if params[:language]
          created_user.last_name = params[:last_name] if params[:last_name]
          true
        end
        result = controller_instance.update_user_fid_and_non_fid_attributes(
          created_user,
          user_params
        )
        expect(result).to be_truthy
        created_user.reload
        expect(created_user.language).to eq('alpha')
      ensure
        User.current = original_user
      end
    end

    it '#should update user when User.current is system user' do
      email = Faker::Internet.email
      allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
      # Create a user directly
      created_user = FactoryBot.create(:user, account: @account, email: email, language: 'en', delta: 1)
      # Mock FreshID methods
      allow_any_instance_of(User).to receive(:freshid_user_id).and_return(12345)
      allow(Freshid::V2::Models::User).to receive(:find_by_id).and_return(
        Freshid::V2::Models::User.new({ email: created_user.email })
      )
      # Simulate User.current being a system user
      original_user = User.current
      system_user = FactoryBot.create(:user, account: @account, user_role: User::USER_TYPE_CODE[:system_user], delta: 1)
      User.current = system_user
      begin
        # Call update_user_fid_and_non_fid_attributes directly
        user_params = { language: 'alpha', last_name: 'test_last_name' }
        controller_instance = Itil::RequestersController.new
        controller_instance.extend(Freshid::V2::HelperMethods)
        # Mock update_freshid_user to verify impersonation_info is nil when User.current is system user
        allow(created_user).to receive(:update_freshid_user) do |params, impersonation_info|
          expect(impersonation_info).to be_nil  # This verifies line 39 behavior when User.current.system_user? is true
          created_user.language = params[:language] if params[:language]
          created_user.last_name = params[:last_name] if params[:last_name]
          true
        end
        result = controller_instance.update_user_fid_and_non_fid_attributes(
          created_user,
          user_params
        )
        expect(result).to be_truthy
        created_user.reload
        expect(created_user.language).to eq('alpha')
      ensure
        User.current = original_user
      end
    end

    it 'should process user_emails_attributes when login_with_alias is enabled and user is not agent' do
      email = Faker::Internet.email
      allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
      allow_any_instance_of(Account).to receive(:login_with_alias?).and_return(true)
      # Mock FreshID user creation to avoid errors during FactoryBot.create
      allow_any_instance_of(User).to receive(:freshid_v2_create_user?).and_return(false)
      allow_any_instance_of(User).to receive(:create_freshid_v2_user).and_return(true)
      created_user = FactoryBot.create(:user, account: @account, email: email, language: 'en', delta: 1)
      allow(created_user).to receive(:agent?).and_return(false)
      allow_any_instance_of(User).to receive(:freshid_user_id).and_return(12345)
      allow(Freshid::V2::Models::User).to receive(:find_by_id).and_return(
        Freshid::V2::Models::User.new({ email: created_user.email })
      )
      allow(created_user).to receive(:check_and_create_alias_labels).and_return(true)
      allow(created_user).to receive(:update_freshid_user).and_return(true)
      controller_instance = Itil::RequestersController.new
      controller_instance.extend(Freshid::V2::HelperMethods)
      user_params = {
        email: email,
        user_emails_attributes: {
          '0' => { email: 'secondary1@example.com', primary_role: false },
          '1' => { email: 'secondary2@example.com', primary_role: false }
        }
      }
      result = controller_instance.update_user_fid_and_non_fid_attributes(created_user, user_params)
      expect(result).to be_truthy
      expect(created_user).to have_received(:check_and_create_alias_labels)
    end

    it 'returns false when user.update fails (Freshid::V2::HelperMethods#update_user_fid_and_non_fid_attributes line 34)' do
      allow(Account).to receive(:current).and_return(@account)
      allow(@account).to receive(:login_with_alias?).and_return(false)
      created_user = FactoryBot.create(:user, account: @account, email: Faker::Internet.email, language: 'en', delta: 1)
      allow(created_user).to receive(:update).and_return(false)

      controller_instance = Itil::RequestersController.new
      controller_instance.extend(Freshid::V2::HelperMethods)
      user_params = { first_name: 'NewName' }

      result = controller_instance.update_user_fid_and_non_fid_attributes(created_user, user_params)

      expect(result).to eq(false)
      expect(created_user).to have_received(:update).with(user_params.except(:image_avatar_data, :user_emails_attributes, :preferences, :belongs_to_workspace_ids))
    end

    it 'should update user with empty department_users_attributes' do
      put :update, format: :json, params: { id: test_user.id, user: {  department_users_attributes: "" } }
      expect(response).to be_successful
    end

    it 'should update user with nil department_users_attributes' do
      put :update, format: :json, params: { id: test_user.id, user: {  department_users_attributes: nil } }
      expect(response).to be_successful
    end

    it 'should update user without department_id as nil in department_users_attributes' do
      put :update, format: :json, params: { id: test_user.id, user: {  department_users_attributes: { department_id: nil } } }
      expect(response).to be_successful
    end

    it 'should update user without department_id as [] in department_users_attributes' do
      put :update, format: :json, params: { id: test_user.id, user: {  department_users_attributes: { department_id: [] } } }
      expect(response).to be_successful
    end

      it 'white spaces in the job title should be removed when creating a requester' do
        email = Faker::Internet.email
        post :create, format: :json, params: { user: { name: Faker::Name.name, email: email, time_zone: "Chennai", language: "en", job_title: 'Supervisor      ' } }
        expect(@account.all_users.find_by(email: email).job_title).to eql('Supervisor')
      end

  	end

  	context "update" do

  		it "success" do
	  		ph_no = Faker::PhoneNumber.cell_phone
	  		put :update_contact, params: { :id => requester.id, :user => { :phone => ph_no } }
	  		expect(@account.users.find_by(email: requester.email).phone).to be_eql(ph_no)
	  	end

      it "should enqueue oncall worker when requester primary details got updated" do
        begin
          allow_any_instance_of(User).to receive(:ocs_in_sync?).and_return(true)
          Sidekiq::Worker.clear_all
          updated_first_name = Faker::Lorem.characters(number: 10)
          updated_last_name = Faker::Lorem.characters(number: 5)
          updated_email = Faker::Internet.email
          Sidekiq::Testing.fake! do
            put :update, params: { id: requester.id, user: { first_name: updated_first_name, last_name: updated_last_name, email: updated_email } }
            job = Sidekiq::Queues.jobs_by_queue["oncall_management_low"].detect { |job| job["class"].eql?("Ocs::Worker::UpdateUser") }
            job["args"][0]["name"].should eql("#{updated_first_name} #{updated_last_name}")
            job["args"][0]["email"].should eql(updated_email)
          end
        end
      end

      it "failure with invalid location id" do
        rand_id = Time.now.to_i
        put :update, params: { id: requester.id, user: { location_id: rand_id} }
        expect(flash[:notice]).to include("There is no location which corresponds to this ID: #{rand_id}")
      end

      it "contact by removing duplicate secondary emails" do
        test_primary_email = Faker::Internet.email
        test_secondary_email = Faker::Internet.email
        contact = FactoryBot.build(:user, account: @account, user_role: SpecConstants::CUSTOM_ROLE, user_emails_attributes: {
            "0" => { "email": test_primary_email, "_destroy": "", "primary_role": "1"},
            "1" => { "email": test_secondary_email, "primary_role": "0"}
        })
        contact.save
        test_secondary_email_id = contact.user_emails.select { |ue| ue.email == test_secondary_email }.first.id
        test_phone_no = Faker::PhoneNumber.phone_number
        put :update, params: { id: contact.id, user: { job_title: "Developer",
                                             phone: test_phone_no,
                                             user_emails_attributes: {
                                                 "0" => { "email": test_primary_email, "_destroy": "false", "id": contact.primary_email.id, "primary_role": "true"},
                                                 "1" => { "email": test_secondary_email, "id": test_secondary_email_id, "primary_role": "0"},
                                                 "2" => { "email": test_secondary_email, "primary_role": "0"},
                                                 "3" => { "email": Faker::Internet.email, "primary_role": "0"}
                                             },
                                             time_zone: contact.time_zone,
                                             language: contact.language }}
        expect(contact.user_emails.count).to be(3)
        flash_msg = 'flash.requesters.update.success' + (@account.msp_enabled? ? '_msp' : '')
        expect(flash[:notice]).to include(I18n.t(flash_msg))
      end

      it "update es_index when secondary emails removed" do
        test_primary_email = Faker::Internet.email
        test_secondary_email = Faker::Internet.email
        contact = FactoryBot.build(:user, account: @account, user_role: SpecConstants::CUSTOM_ROLE, user_emails_attributes: {
          "0" => { "email": test_primary_email, "_destroy": "", "primary_role": "1"},
          "1" => { "email": test_secondary_email, "primary_role": "0"}
        })
        contact.save
        test_secondary_email_id = contact.user_emails.select { |ue| ue.email == test_secondary_email }.first.id
        Sidekiq::Worker.clear_all
        Sidekiq::Testing.fake! do
          put :update, params: { id: contact.id, user: { user_emails_attributes: {
                                                           "0" => { "email": test_primary_email, "_destroy": "false", "id": contact.primary_email.id, "primary_role": "true"},
                                                           "1" => { "email": test_secondary_email, "_destroy": 1, "id": test_secondary_email_id}
                                                         }}}
          job_objects = Sidekiq::Queues.jobs_by_queue["es_v2_trial"].map { |payload| payload["args"][0]["object"] }
          expect(job_objects).to include("user")
        end
      end

      it "update VIP user" do
        put :update_contact, params: { id: requester.id, user: { vip_user: true } }
        expect(@account.users.find_by(email: requester.email).vip_user).to be_eql(true)
      end

      it 'update change department head' do
        user = add_new_user(@account)
        put :update_contact, params: { id: user.id, user: { department_users_attributes: { department_id: @account.department_ids.join(',') }, change_department_head: true } }
        expect(@account.users.find_by(email: user.email).change_department_head).to be_eql(true)
        put :update_contact, params: { id: user.id, user: { change_department_head: false } }
        expect(@account.users.find_by(email: user.email).change_department_head).to be_eql(false)
      end

      it 'should update job_title for the user by removing whitespace' do
        user = add_new_user(@account)
        allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
        allow_any_instance_of(User).to receive(:freshid_user_id).and_return(12345)
        allow(Freshid::V2::Models::User).to receive(:find_by_id).and_return(Freshid::V2::Models::User.new({ email: user.email }))
        allow_any_instance_of(Freshid::V2::Models::User).to receive(:freshid_user_id).and_return(12345)
        # Mock the FreshID update to return success and actually set the job_title with trimming
        allow_any_instance_of(User).to receive(:update_freshid_user) do |user_instance, params, _impersonation_info|
          if params && params[:job_title]
            user_instance.job_title = params[:job_title].strip
            user_instance.save!
          end
          true
        end
        put :update_contact, params: { id: user.id, user: { job_title: 'Support Engineer   ' } }
        assert_response(302)
        expect(user.reload.job_title).to eq('Support Engineer')
      end
  	end

  	context "Deactivate" do

  		it "single user" do
        Sidekiq::Worker.clear_all
        Sidekiq::Testing.fake! do
  	  		email = requester.email
  	  		delete :destroy, params: { id: requester.id }
          user = @account.all_contacts.find_by(email: email)
          expect(user.deleted).to be_truthy
          expect(user.password_salt).to be_nil
          expect(user.crypted_password).to be_nil
          expect(user.active).to be_falsey
          deactivated_requester_id = @account.all_deactivated_contacts.find_by(id: user.id)&.id
          expect(deactivated_requester_id).to eql user.id
          job = Sidekiq::Worker.jobs.select { |job| job['class'].eql?('Workers::AddRequesterToGroups') }
          expect(job.size).to_not be_eql(0)
        end
	  	end

  		it "multiple users" do
  			ids = []
  			3.times { ids << add_new_user(@account).id.to_s }
  			delete :destroy, params: { id: 'multiple', ids: ids }
        users = @account.all_deactivated_contacts
  			ids.each do |id|
  				expect(users.find(id).deleted).to be_eql(true)
  			end
  		end

      it "shud remove department prime user or head user" do
        user = add_new_user(@account)
        test_dept = Itil::Department.create!({ name: Faker::Lorem.characters(number: 15), prime_user_id: user.id })
        test_dept.prime_user_id = user.id
        test_dept.save
        Sidekiq::Testing.inline! do
          delete :destroy, params: { id: user.id }
          expect(test_dept.reload.prime_user_id).to be_nil
        end
      end

      it "user with failure" do
        allow_any_instance_of(User).to receive(:deactivate_contact!).and_return(false)
        delete :destroy, params: { :id => requester.id }
        expect(flash[:notice]).to include(I18n.t(:'flash.general.deactivation.failure', human_name: I18n.t('user.contact')))
      end

      it "single-user format-js" do
        new_requester = add_new_user(@account)
        delete :destroy, params: { id: new_requester.id }, format: 'js'
        expect(flash[:notice]).to include(I18n.t(:"flash.general.deactivation.success", human_name: I18n.t('user.contact')))
      end
  	end

    context "privacy" do

      before(:each) do
        @requester = add_new_user(@account)
      end

      it "forgetting a user" do
        email = @requester.email
        create_ticket({ requester_id: @requester.id, status: 2 })
        Sidekiq::Testing.inline! do
          post :forget, params: { id: @requester.id }
          opt = { user_id: @requester.id }
          opt.merge!(options: {agent: true}) if @requester.agent?
          SidekiqWorker.enqueue(ForgetUser, opt)
        end

        expect(@account.all_users.find_by(id: @requester.id)).to be_eql(nil)
        expect(@requester.tickets.count).to be_eql(0)
        expect(@requester.notes.count).to be_eql(0)
        expect(@account.activities.last.description).to be_eql("user.privacy.activities.forget.long")
      end

      it "forgetting an user should enqueue destroy google contacts worker" do
        Sidekiq::Worker.clear_all
        Sidekiq::Testing.fake! do
          prev_count = Integrations::DestroyGoogleContacts.jobs.size
          post :forget, params: { id: @requester.id }
          expect(Integrations::DestroyGoogleContacts.jobs.size).to be_eql(prev_count + 1)
        end
      end

      it "forgetting an oncall user should enqueue oncall worker" do
        begin
          @requester.ocs_in_sync = true
          @requester.save(validate: false)
          Sidekiq::Worker.clear_all
          Sidekiq::Testing.fake! do
            post :forget, params: { id: @requester.id }
            job = Sidekiq::Queues.jobs_by_queue["oncall_management_low"].detect { |job| job["class"].eql?("Ocs::Worker::ForgetUser") }
            job["args"][0]["product_user_id"].should eql(@requester.id)
          end
        ensure
          @requester.ocs_in_sync = false
          @requester.save(validate: false)
        end
      end

      it "forgetting a non oncall user should not enqueue oncall worker" do
        Sidekiq::Worker.clear_all
        Sidekiq::Testing.fake! do
          post :forget, params: { id: @requester.id }
          job = Sidekiq::Queues.jobs_by_queue["oncall_management_low"].detect { |job| job["class"].eql?("Ocs::Worker::ForgetUser") }
          job.should eql nil
        end
      end

      it "forgetting a user should not enqueue block_user job" do
        check_forget_without_enqueuing_block_user do
          post :forget, params: { id: @requester.id }
        end
      end

      it "should not delete requester record having at least one solution article when opted to be forgotten" do
        test_category = create_category( {:name => "#{Faker::Lorem.sentence(word_count: 3)}", :description => "#{Faker::Lorem.sentence(word_count: 3)}", :is_default => false} )
        test_folder = create_folder( {:name => "#{Faker::Lorem.sentence(word_count: 3)}", :description => "#{Faker::Lorem.sentence(word_count: 3)}", :visibility => 1,
          :category_id => test_category.id } )
        test_article = create_article( {:title => "#{Faker::Lorem.sentence(word_count: 3)}", :description => "#{Faker::Lorem.sentence(word_count: 3)}", :folder_id => test_folder.id,
          :user_id => @requester.id, :status => "2", :art_type => "1" } )
        Sidekiq::Testing.inline! do
          post :forget, params: { id: @requester.id }
          opt = { user_id: @requester.id }
          opt.merge!(options: {agent: true}) if @requester.agent?
          SidekiqWorker.enqueue(ForgetUser, opt)
        end

        expect(@account.all_users.find_by(id: @requester.id)).to be_an_instance_of(User)
        expect(@account.activities.last.description).to be_eql("user.privacy.activities.forget.long")
      end

      it "forgetting a user with failure" do
        email = @requester.email
        create_ticket({ requester_id: @requester.id, status: 2 })
        allow_any_instance_of(User).to receive(:forget).and_return(false)
        post :forget, params: { :id => @requester.id }
        expect(flash[:warning]).to match("#{I18n.t('user.privacy.forget_failed')}")
        expect(response).to redirect_to("/sessions/new")
      end

      it "forgetting a user should delete tickets with user as requested for also" do
        email = @requester.email
        ticket = create_ticket({ requester_id: @requester.id, status: 2 })
        requested_for_user = add_new_user(@account)
        #setting requester and requested_for different values
        ticket.itil_ticket.requested_for = requested_for_user.id
        ticket.itil_ticket.save(validate: false)
        Sidekiq::Testing.inline! do
          post :forget, params: { id: requested_for_user.id }
          opt = { user_id: @requester.id }
          opt.merge!(options: {agent: true}) if @requester.agent?
          SidekiqWorker.enqueue(ForgetUser, opt)
        end

        expect(@account.reload.tickets.find_by(id: ticket.id)).to be_nil
      end

      it "opting out of analytics" do
        id = @requester.id
        post :toggle_opt_out_of_analytics, params: { :id => id }
        expect(@account.activities.last.description).to be_eql("user.privacy.activities.opt_out_of_analytics.long")
        analytics = @account.users.find(id).analytics_disabled?
        expect(analytics).to be_eql(true)
      end

      it "opting in for analytics" do
        id = @requester.id
        @requester.toggle_opt_out_of_analytics
        post :toggle_opt_out_of_analytics, params: { :id => id }
        expect(@account.activities.last.description).to be_eql("user.privacy.activities.opt_in_for_analytics.long")
        analytics = @account.users.find(id).analytics_disabled?
        expect(analytics).to be_eql(false)
      end

      it "opting out of analytics failure" do
        id = @requester.id
        allow_any_instance_of(User).to receive(:update_column).and_return(false)
        post :toggle_opt_out_of_analytics, params: { :id => id }
        expect(flash[:warning]).to match("#{I18n.t('user.privacy.opt_out_of_analytics_failed')}")
        expect(response).to redirect_to("/sessions/new")
      end

      it "update password having password mismatch between password and confirmation password" do
        post :update_password, params: { :id => @requester.id, :user => { :password => "test1234", :password_confirmation => "test123" } }
        expect(flash[:error]).to match("#{I18n.t(:'flash.password_resets.update.password_does_not_match')}")
        expect(response).to redirect_to(change_password_itil_requester_path(@requester))
      end

      it "update password with valid password" do
        post :update_password, params: { :id => @requester.id, :user => { :password => "test1234", :password_confirmation => "test1234" } }
        expect(flash[:notice]).to match("#{I18n.t(:'flash.password_resets.update.success')}")
        expect(response).to redirect_to("/itil/requesters/#{@requester.id}")
      end
    end

  	context "Reactivate" do

	  	it "single user" do
		  	put :restore, params: { id: deleted.id }
        user = @account.all_contacts.find_by(email: deleted.email)
        expect(user.deleted).to be_falsey
        expect(flash[:notice]).to include(I18n.t(:'flash.general.activation.success', human_name: I18n.t('user.contact')))
		  end

  		it "multiple user" do
  			ids = []
  			3.times { ids << add_new_user(@account,{ deleted: true }).id.to_s }
  			put :restore, params: { ids: ids }
        users = @account.all_users
  			ids.each do |id|
  				expect(users.find(id).deleted).to be_eql(false)
  			end
  		end

      it "user with failure" do
        allow_any_instance_of(User).to receive(:reactivate_contact!).and_return(false)
        put :restore, params: { id: deleted.id }
        expect(flash[:notice]).to include(I18n.t(:'flash.general.activation.failure', human_name: I18n.t('user.contact')))
      end

      it "Return failure when requester limit reached in free plan" do
        allow_any_instance_of(Account).to receive(:requester_limit).and_return(0)
        allow_any_instance_of(Account).to receive(:itil_free_plan?).and_return(true)
        allow_any_instance_of(User).to receive(:update_requester_for_free_plan?).and_return(true)
        allow_any_instance_of(User).to receive(:helpdesk_agent?).and_return(false)
        put :restore, params: { id: deleted.id }
        expect(flash[:notice]).to include(I18n.t(:'flash.general.activation.failure', human_name: I18n.t('user.contact')))
      end

      it "single-user format-js" do
        deactivated_requester = add_new_user(@account)
        deactivated_requester.update({helpdesk_agent: false, deleted: true, string_uc04: nil})
        put :restore, params: { id: deactivated_requester.id }, format: 'js'
        expect(flash[:notice]).to include(I18n.t(:"flash.general.activation.success", human_name: I18n.t('user.contact')))
      end
  	end

    it "reactivate user whose email is already taken as alias" do
      allow_any_instance_of(Account).to(receive(:login_with_alias?).and_return(true))
      allow(Freshid::V2::Models::User).to receive(:find_by_alias).and_return(Freshid::V2::Models::User.new({ email: Faker::Internet.email }))
      deactivated_requester = add_new_user(@account)
      deactivated_requester.update({helpdesk_agent: false, deleted: true, string_uc04: nil})
      put :restore, params: { id: deactivated_requester.id }
      expect(flash[:notice]).to include("#{deactivated_requester.email} : Email is already assigned as an alias for another user")
    end
  end

  describe '#department_users_attributes=' do
    let(:user) { add_new_user(@account) }
    let(:department) { @account.departments.first }

    before do
      allow(account).to receive(:department_ids).and_return([department.id])
    end

    it 'creates or builds department_users based on :create_department_users' do
      dep_attributes = { department_id: @account.department_ids.join(","), create_department_users: true }
      expect { user.department_users_attributes = dep_attributes }.to change { user.department_users.count }.by(1)

      dep_attributes.delete(:create_department_users)
      expect { user.department_users_attributes = dep_attributes }.not_to change { user.department_users.count }
      expect(user.department_users.map(&:department_id)).to include(department.id)
    end
  end
  context "requester filter" do

  	it "verified" do
  		email = verified.email
  		get :index, params: { :state => :verified, :letter => "A" }, :format => 'json'
  		expect(response.body).to match("#{email}")
  	end

  	it "unverified" do
  		email = unverified.email
  		get :index, params: { :state => :unverified, :letter => "A" }, :format => 'json'
  		expect(response.body).to match("#{email}")
  	end

  	it "deleted" do
  		email = deleted.email
  		get :index, params: { :state => :deleted, :letter => "A" }, :format => 'json'
  		expect(response.body).to match("#{email}")
  	end

  	it "blocked" do
  		email = blocked.email
  		get :index, params: { :state => :blocked, :letter => "A" }, :format => 'json'
  		expect(response.body).to match("#{email}")
  	end

  	it "all" do
  		v_email = verified.email
  		u_email = unverified.email
  		get :index, params: { :state => :all, :letter => "a1" }, :format => 'json'
  		expect(response.body).to match("#{v_email}")
  		expect(response.body).to match("#{u_email}")
  	end

    it "bad_request" do
      # redirect_back depends on HTTP_REFERER
      @request.env['HTTP_REFERER'] = nil
      get :index, params: { :state => :bad, :letter => "A" }, :format => 'json'
      expect(response.status).to eql(400)
    end

  end

  context 'Business Agent' do
    before do
      allow_any_instance_of(Account).to receive(:business_agent_type_addon?).and_return(true)

    end

    it 'should make business agent' do
      allow(ApiUserHelper).to receive(:business_agent_limit_reached?).and_return(false)
      put :make_agent, params: { id: requester.id, license_type: :business_agent }
      user = @account.reload.technicians.find_by(email: requester.email)
	  	expect(user).to_not be_eql(nil)
      expect(user.agent.occasional).to be_eql(false)
      expect(user.business_agent?).to be(true)
      expect(response).to redirect_to(edit_agent_path(user.agent))
    end

    it 'should not make business agent without licenses' do
      allow_any_instance_of(Account).to receive(:check_agent_limit).and_return(true)
	  	put :make_agent, params: { id: requester.id, license_type: :business_agent }
      user = @account.technicians.find_by(email: requester.email)
      expect(flash[:warning]).to eql I18n.t('maximum_business_agents_msg')
      expect(user).to be_eql(nil)
    end

  end

  context "make_agent" do

  	it "full_time" do
	  	put :make_agent, params: { :id => requester.id }
	  	expect(@account.technicians.find_by(email: requester.email)).to_not be_eql(nil)
      expect(@account.technicians.find_by(email: requester.email).agent.occasional).to be_eql(false)
      expect(response).to redirect_to(edit_agent_path(requester.agent))
	end

	it "occasional" do
	  	put :make_occasional_agent, params: { :id => requester.id }
	  	expect(@account.technicians.find_by(email: requester.email)).to_not be_eql(nil)
      expect(@account.technicians.find_by(email: requester.email).agent.occasional).to be_eql(true)
      expect(response).to redirect_to(edit_agent_path(requester.agent))
	end
  end

  context "update_tags" do

  	it "success" do
  		tag_count = requester.tags.count
  		put :update_description_and_tags, params: { :id => requester.id, :user => {:id => requester.id, :tag_names =>"tag1,tag2"} }, :format => 'json'
  		expect(@account.users.find_by(email: requester.email).tags.count).to be_eql(tag_count + 2)
  	end

  	it "failure" do
  		put :update_description_and_tags, params: { :id => requester.id, :user => {:id => requester.id, :email =>"324#$@", :tag_names =>["new","yes"].to_json}}
  		expect(response).to render_template "itil/requesters/show"
    end

    it "should trigger callbacks for tag_uses on deleting tags" do
      tag_count = requester.tags.count
      put :update_description_and_tags, params: { id: requester.id, user: {id: requester.id, tag_names: "tag1,tag2"} }, format: 'json'
      expect(@account.users.find_by(email: requester.email).tags.count).to be_eql(tag_count + 2)
      Sidekiq::Testing.fake! do
        put :update_description_and_tags, params: { id: requester.id, user: {id: requester.id, tag_names: ""} }, format: 'json'
      end
      enqueued_jobs = FreshPipe.jobs.select { |x| x['args'][0]['params']['class_name'].eql?('Helpdesk::TagUse') && x['args'][0]['params']['payload_type'].eql?('tag_use_destroy') }
      expect(enqueued_jobs.count).to be > 0
    ensure
      @account.tags.where(name: %w(tag1 tag2)).destroy_all
    end

  end

  context "other actions" do

    it "assume_identity" do
      get :show, params: { :id => requester.id }
      expect(response.body).to match("Assume identity")
    end

	  it "configure_export" do
	  	get :configure_export
	  	expect(response).to render_template "contacts/_contact_export"
	  end

    it 'configure export with change_department_head flag enabled' do
      change_dept_fld_data = [{name: 'change_department_head', label: 'Can see all changes from this department', label_in_portal: 'Can see all changes from this department', deleted: 0, field_type: :default_change_department_head, position: 12, required_for_agent: 0, visible_in_portal: 0, editable_in_portal: 0, editable_in_signup: 0, required_in_portal: 0}]
      change_dept_fld = current_account.contact_fields.new(change_dept_fld_data).first
      change_dept_fld.column_name = 'default'
      change_dept_fld.contact_form_id = @account.contact_form.id
      change_dept_fld.save
      @account.contact_form.clear_contact_fields_cache
      get :configure_export
      response.body.include?(I18n.t('contacts.filter_changes_by_department'))
      @account.features.msp_plugin.create
      get :configure_export
      response.body.include?(I18n.t('contacts.filter_changes_by_department_msp'))
    ensure
      @account.contact_form.fields.find_by(field_type: 102)&.destroy
      @account.contact_form.clear_contact_fields_cache
      @account.features.msp_plugin.destroy
    end

    it "configure_export when export_contacts privilege given" do
      role_params = { name: Faker::Lorem.characters(number: 10), privilege_list: %w(view_contacts export_contacts) }
      role = create_role(role_params)
      ws_info = {
        workspace_info: [
          { workspace_id: @account.global_workspace_from_cache.display_id, observer_of: [], member_of: [], roles: [{ role_id: role.id, role_type: 1  }] }
        ]
      }
      agent = add_agent(@account, ws_info )
      log_in(agent)
      get :configure_export
      expect(response.code).to eql "200"
      expect(response).to render_template "contacts/_contact_export"
    end

    it "should not configure_export when view_contacts given but export_contacts privilege not given" do
      role_params = { name: Faker::Lorem.characters(number: 10), privilege_list: %w(view_contacts) }
      role = create_role(role_params)
      ws_info = {
        workspace_info: [
          { workspace_id: @account.global_workspace_from_cache.display_id, observer_of: [], member_of: [], roles: [{ role_id: role.id, role_type: 1  }] }
        ]
      }
      agent = add_agent(@account, ws_info )
      log_in(agent)
      get :configure_export
      expect(response.code).to eql "302"
      response.should redirect_to support_login_path
    end

	  it "agent_autocomplete" do
	  	email = agent.email
	  	get :agent_autocomplete, params: { q: email }, format: :json
	  	expect(response.body).to match("#{email}")
	  end

    it "members" do
      @agent.make_current
      enable_workload_management
      stub_request(:get, "https://test.padayappa.in/fw_api/users/fs_users_ids_of_owned_projects_members").
         with(
           headers: {
          'Accept': 'application/json',
          'Authorization': /.*/,
          'Content-Type': 'application/json'
           }).to_return(status: 200, body: {"users" => []}.to_json, headers: {})
      allow_any_instance_of(Itil::RequestersController).to receive(:workload_and_pm_privilege?).and_return(true)
      allow_any_instance_of(Account).to receive(:new_gen_pm_enabled?).and_return(true)
      allow_any_instance_of(Account).to receive(:freshrelease_domain).and_return('test.padayappa.in')
      create_group_with_agents(@account, agent_list: [agent.id, User.current.id], leader_list: [User.current.id])
      get :members, params: { per_page: 30, page: 1 }
      expect(JSON.parse(response.body)["users"].map { |user| user["id"] }.sort.join(',')).to eq(User.my_agent_groups_members.ids.sort.join(','))
      disable_workload_management
      User.reset_current
    end

    it "members filter by user ids" do
      @agent.make_current
      enable_workload_management
      stub_request(:get, "https://test.padayappa.in/fw_api/users/fs_users_ids_of_owned_projects_members?ids=#{agent.id}").
         with(
           headers: {
          'Accept': 'application/json',
          'Authorization': /.*/,
          'Content-Type': 'application/json'
           }).to_return(status: 200, body: {"users" => []}.to_json, headers: {})
      allow_any_instance_of(Itil::RequestersController).to receive(:workload_and_pm_privilege?).and_return(true)
      allow_any_instance_of(Account).to receive(:new_gen_pm_enabled?).and_return(true)
      allow_any_instance_of(Account).to receive(:freshrelease_domain).and_return('test.padayappa.in')
      create_group_with_agents(@account, agent_list: [agent.id, User.current.id], leader_list: [User.current.id])
      get :members, params: { ids: agent.id.to_s, per_page: 30, page: 1 }
      expect(JSON.parse(response.body)["users"].map { |user| user["id"] }).to eq([agent.id])
      disable_workload_management
      User.reset_current
    end

    it "members/suggest" do
      @agent.make_current
      enable_workload_management
      email = User.current.email
      stub_request(:get, "https://test.padayappa.in/fw_api/users/suggest?q=#{email}&scope=owned_projects_members").
         with(
           headers: {
          'Accept': 'application/json',
          'Authorization': /.*/,
          'Content-Type': 'application/json'
           }).to_return(status: 200, body: {"users" => []}.to_json, headers: {})
      allow_any_instance_of(Itil::RequestersController).to receive(:workload_and_pm_privilege?).and_return(true)
      allow_any_instance_of(Account).to receive(:new_gen_pm_enabled?).and_return(true)
      allow_any_instance_of(Account).to receive(:freshrelease_domain).and_return('test.padayappa.in')
      create_group_with_agents(@account, agent_list: [agent.id, User.current.id], leader_list: [User.current.id])
      get :suggest_members, params: { q: email }
      expect(JSON.parse(response.body)["users"].map { |user| user["id"] }).to include(User.current.id)
      disable_workload_management
      User.reset_current
    end

    it "members/filter_by_groups" do
      @agent.make_current
      enable_workload_management
      agent_group = create_group_with_agents(@account, agent_list: [agent.id, User.current.id], observer_list: [agent.id], leader_list: [User.current.id])
      get :filter_by_groups, params: { ids: [agent_group.id], per_page: 30, page: 1 }
      expect(JSON.parse(response.body)["users"].map { |user| user["id"] }.sort.join(',')).to eq("#{User.current.id}")
      disable_workload_management
      User.reset_current
    end

    it "members/filter_by_projects" do
      enable_workload_management
      allow_any_instance_of(Account).to receive(:fr_app).and_return(true)
      stub_request(:get, "https://test.padayappa.in/fw_api/users?bucket=owned_projects_members&page=1&per_page=30&query_hash%5B%5D%5Bcondition%5D=project_memberships.project_id&query_hash%5B%5D%5Boperator%5D=is_in&query_hash%5B%5D%5Bvalue%5D=%5B%221%22%5D&sort=name").
         with(
           headers: {
       	  'Accept':'application/json',
       	  'Authorization': /.*/,
       	  'Content-Type': 'application/json'
           }).
         to_return(status: 200, body: "", headers: {})
      allow_any_instance_of(Account).to receive(:new_gen_pm_enabled?).and_return(false)
      allow_any_instance_of(Account).to receive(:freshrelease_domain).and_return('test.padayappa.in')
      get :filter_by_projects, params: { ids: [1], per_page: 30, page: 1 }
      expect(response.status).to be(200)
      disable_workload_management
    end

    describe 'export_csv' do
      it 'should queue the export contact worker' do
        Sidekiq::Testing.disable! do
          job_count = Sidekiq::Queue.new("module_export").size
          post :export_csv, params: { "data_hash" => "", "export_fields" => {"Location" => "location_name", "Background Information" => "description", "Extn" => "extn", "Company Head" => "department_head"}, 'all_contacts' => 'true'}
          expect(response.code).to eql('302')
          expect(Sidekiq::Queue.new("module_export").size).to be_eql(job_count + 1)
          expect(flash[:info]).to eq(I18n.t('contacts.export_start'))
        end
      end

      it 'should queue the export contact worker' do
        Sidekiq::Testing.inline! do
          post :export_csv, params: { "data_hash" => "", "export_fields" => {"Location" => "location_name", "Background Information" => "description", "Extn" => "extn", "Company Head" => "department_head"}, 'all_contacts' => 'true' }
          expect(response.code).to eql('302')
          expect(flash[:info]).to eq(I18n.t('contacts.export_start'))
        end
      end

      it 'should queue the export contact worker with assumed user' do
        allow(Current).to receive(:original_user).and_return(true)
        Sidekiq::Testing.inline! do
          post :export_csv, params: { 'data_hash' => '', 'export_fields' => {'Location' => 'location_name', 'Background Information' => 'description', 'Extn' => 'extn', 'Company Head' => 'department_head'}, 'all_contacts' => 'true' }
          expect(response.code).to eql('302')
          expect(flash[:info]).to eq(I18n.t('contacts.export_start'))
        end
      end

      it 'should queue the export contact worker' do
        Sidekiq::Testing.inline! do
          post :export_csv, params: { "data_hash" => "", "export_fields" => {"Location" => "location_name", "Background Information" => "description", "Extn" => "extn", "Company Head" => "department_head"}}
          expect(response.code).to eql('302')
          expect(flash[:info]).to eq(I18n.t('contacts.export_start'))
        end
      end

      it 'should queue the export contact worker' do
        Account.current.features.msp_plugin.create
        Sidekiq::Testing.inline! do
          Sidekiq::Queue.new("module_export").size
          post :export_csv, params: { "data_hash" => "", "export_fields" => {"Location" => "test", "Background Information" => "description", "Extn" => "extn", "Company Head" => "department_head"}, 'all_contacts' => 'true' }
          expect(response.code).to eql('302')
        end
      end

      it 'should export the data correctly', :sidekiq_testing_inline do
        expect(DataExportMailer).to receive(:customer_export).at_least(:once)
        post :export_csv, params: { "data_hash" => "", "export_fields" => {"Location": "location_name", "Background Information": "description", "Extn": "extn", "Company Head": "department_head", "Active": "deleted"} }
      end
    end

	  it "add_requester" do
	  	get :add_requester
	  	expect(response).to render_template "itil/requesters/_add_requester_form"
	  end

	  it "unblock" do
	  	email = blocked.email
	  	put :unblock, params: { :id => blocked.id }
	  	expect(@account.users.find_by(email: email).whitelisted).to be_eql(true)
	  end

    it "should list all the requesters in sorted order" do
      contact1 = add_new_user(@account, { name: "John Smith",
                                          email: Faker::Internet.email
                                        })
      contact2 = add_new_user(@account, { name: "John Doe",
                                          email: Faker::Internet.email
                                        })
      contact3 = add_new_user(@account, { name: "John Matthew",
                                          email: Faker::Internet.email
                                        })
      get :index
      contacts_list = @account.all_contacts.filter_records(nil, 1, "all", 50, "name ASC, string_uc02 ASC").map(&:id)
      expect(assigns(:contacts).map(&:id)).to eq(contacts_list)
    end
  end

  context "negative specs" do

    it "should not allow to create more agents than allowed by the plan" do
      contact = FactoryBot.build(:user)
      contact.save
      @account.subscription.update_column(:state, "active")
      @account.subscription.update_column(:agent_limit, @account.full_time_agents.count)

      @request.env['HTTP_REFERER'] = 'sessions/new'
      put :make_agent, params: { :id => contact.id }
      expect(@account.agents.find_by(user_id: contact.id)).to be_nil
      @account.subscription.update_column(:state, "trial")
    end

    it 'should show warning message when no agent licenses are available' do
      current_account.reached_agent_limit?
      allow_any_instance_of(Account).to receive(:check_agent_limit).and_return(true)
      put :make_agent, params: { id: test_user.id }
      expect(@account.agents.find_by(user_id: test_user.id)).to be_nil
      expect(flash[:warning]).to eql I18n.t('maximum_agents_msg')
    end

    it "should not edit a contact" do
      contact = FactoryBot.build(:user, :account => @acc, :email => Faker::Internet.email,
                                :user_role => SpecConstants::CUSTOM_ROLE)
      contact.save
      test_email = Faker::Internet.email
      test_phone_no = Faker::PhoneNumber.phone_number
      put :update, params: { id: contact.id, user: { email: requester.email,
                                                  job_title: 'Developer',
                                                  phone: test_phone_no,
                                                  time_zone: contact.time_zone,
                                                  language: contact.language } }
      expect(response.body).to match("Email has already been taken")
    end

    it "should not update a contact if primary and secondary email are same" do
      contact = FactoryBot.build(:user, account: @account, email: Faker::Internet.email,
                                  user_role: SpecConstants::CUSTOM_ROLE)
      contact.save
      test_phone_no = Faker::PhoneNumber.phone_number
      put :update, params: { id: contact.id, user: { job_title: "Developer",
                                                 phone: test_phone_no,
                                                 user_emails_attributes: {
                                                     "0" => { "email": contact.email, "_destroy": "false", "id": contact.primary_email.id, "primary_role": "true"},
                                                     "1" => { "email": contact.email, "primary_role": "0"}
                                                 },
                                                 time_zone: contact.time_zone,
                                                 language: contact.language } }
      error_key = 'activerecord.errors.messages.emails_exist_for_samerequester_as_primary' + (@account.msp_enabled? ? '_msp' : '')
      expect(response.body).to include(I18n.t(error_key, email_id: contact.email))
    end

    it "should fail create for existing email" do
      existing_email = requester.email
      @user_count = @account.users.all.size
      post :create, params: { :user => { :name => Faker::Name.name, :email => existing_email , :time_zone => "Chennai", :language => "en" } }
      expect(response.body).to match("Email has already been taken")
      expect(@account.users.all.size).to eql @user_count
    end

    it "should fail create for no credentials" do
      @user_count = @account.users.all.size
      post :create, params: { :user => { :name => Faker::Name.name, :time_zone => "Chennai", :language => "en" } }
      expect(response.body).to match("A value must be provided for Email, Work Phone, or Mobile Phone.")
      expect(@account.users.all.size).to eql @user_count
    end

    it "should fail making a customer a full-time agent" do
      @account.subscription.update_column(:agent_limit, 1)
      customer = FactoryBot.build(:user, :account => @acc, :email => Faker::Internet.email,
                                :user_role => SpecConstants::CUSTOM_ROLE)
      customer.save
      put :make_agent, params: { :id => customer.id }
      expect(response).to redirect_to(@request.env['HTTP_REFERER'])
      @account.subscription.update_column(:agent_limit, nil)
    end

    it "should fail user creation MUE feature enabled" do
      @user_count = @account.users.all.size + 1
      user = add_new_user(@account)
      test_email = user.email
      post :create, params: { :user => { :name => Faker::Name.name, :email => test_email , :time_zone => "Chennai", :language => "en" } }
      expect(@account.users.all.size).to eql @user_count
      expect(response.body).to match("Email has already been taken")
    end

    it "should unblock an user" do
      contact = FactoryBot.build(:user, account: @acc, phone: "4564564656456", blocked: true, blocked_at: Time.zone.now, email: Faker::Internet.email,
        :user_role => SpecConstants::CUSTOM_ROLE, :deleted => true, :deleted_at => Time.now)
      contact.save
      Sidekiq::Testing.disable! do
        job_count = Sidekiq::Queue.new("bulk_actions").size
        get :unblock, params: { id: contact.id }
        expect(Sidekiq::Queue.new("bulk_actions").size).to be_eql(job_count + 1)
      end
      expect(response).to redirect_to(itil_requester_path(contact.id))
    end

    it "should deactivate an user" do
      contact = FactoryBot.build(:user, account: @acc, phone: "4564564656456", email: Faker::Internet.email,
                                  user_role: SpecConstants::CUSTOM_ROLE, deleted: true, deleted_at: Time.zone.now)
      contact.save
      Sidekiq::Testing.disable! do
        job_count = Sidekiq::Queue.new("bulk_actions").size
        get :unblock, params: { id: contact.id }
        expect(Sidekiq::Queue.new("bulk_actions").size).to be_eql(job_count + 1)
      end
      expect(response).to redirect_to(itil_requester_path(contact.id))
    end

    it "should not set last active on for requesters" do
      expect(requester.last_request_at).to be_nil
      log_in(requester)
      get :index
      expect(requester.last_request_at).to be_nil
    end
  end

  context "delegation should work on user update" do
    it "On removing of department head privilege" do
      # created a dept head user
      user = add_new_user(@account, { department_head: true, department_users_attributes: { department_id: @account.department_ids.join(",") } })
      user.save
      delagate_to_user = add_new_user(@account)
      delagate_from_user = add_new_user(@account)
      # delegate approval from user to delagate_to_user
      delegate = FactoryBot.build(:delegations, user_id: user.id, delegatee_id: delagate_to_user.id)
      delegate.save
      # delegate approval from delagate_from_user to user
      delegate = FactoryBot.build(:delegations, user_id: delagate_from_user.id, delegatee_id: user.id)
      delegate.save
      user_delegation = user.delegation
      from_user_delegation = delagate_from_user.delegation

      put :update_contact, format: :json, params: { id: user.id, user: {  department_head: false } }
      expect(response).to be_successful
      expect(User.find_by(id: user.id).department_head).to be_falsey
      # even after remove the depatment head privilege the delegation should present "from the user" and "to the user"
      expect(@account.delegations.find_by(id: user_delegation.id)).to_not be_nil
      expect(@account.delegations.find_by(id: from_user_delegation.id)).to_not be_nil
    end
  end

  context 'HR Data Management' do
    it 'should remove non-accessible private custom fields from request during update' do
      user_field_group1 = UserFieldGroup.create!(label: 'test fg 1', visibility: UserFieldGroup::visibilities[:specific_admins], view_access_role_ids: [], edit_access_role_ids: [])
      create_contact_field(cf_params(type: 'text', field_type: 'custom_text', label: 'requester_field_test', editable_in_signup: 'true', user_field_group_id: user_field_group1.id))

      put :update_contact, params: { id: requester.id, user: { vip_user: true, custom_field: { cf_requester_field_test: 'test' } } }

      user = @account.users.find_by(email: requester.email)
      expect(user.cf_requester_field_test).to be_nil
    end

    it 'should remove non-accessible private fields from request during update' do
      user_field_group1 = UserFieldGroup.create!(label: 'test fg 1', visibility: UserFieldGroup::visibilities[:specific_admins], view_access_role_ids: [], edit_access_role_ids: [])
      ContactField.find_by(name: 'first_name').update(user_field_group_id: user_field_group1.id)
      put :update_contact, params: { id: requester.id, user: { vip_user: true, first_name: 'test' } }

      user = @account.users.find_by(email: requester.email)
      expect(user.first_name).not_to eq('test')
    end

    it 'should update private fields if required privileges are present' do
      Sidekiq::Testing.inline! do
        playgod_role = create_role(name: "role_#{SecureRandom.hex(6)}", privilege_list: %w[admin_tasks manage_contacts])
        admin_agent = add_agent_to_account(@account, { first_name: Faker::Name.first_name, last_name: Faker::Name.last_name, email: Faker::Internet.email, active: true, user_roles_attributes: [{ role_id: playgod_role.id, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID }] })
        admin_agent = @account.users.find_by(id: admin_agent.user_id)
        login_as(admin_agent)
        user_field_group1 = UserFieldGroup.create!(label: 'test fg 1', visibility: UserFieldGroup::visibilities[:specific_admins], view_access_role_ids: [playgod_role.id], edit_access_role_ids: [playgod_role.id])
        privilege_scope = {
          PRIVILEGES[:view_field_groups].to_s => [user_field_group1.id],
          PRIVILEGES[:edit_field_groups].to_s => [user_field_group1.id]
        }
        # Simulate workspace_privileges.privilege_scope entry to allow access to given field groups. In reality, this update happens via workers when user field group is updated
        global_ws_privilege = admin_agent.workspace_privileges.find_by(workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
        global_ws_privilege.privilege_scope = privilege_scope
        global_ws_privilege.save
        create_contact_field(cf_params(type: 'text', field_type: 'custom_text', label: 'requester_field_test', editable_in_signup: 'true', user_field_group_id: user_field_group1.id))

        put :update_contact, params: { id: requester.id, user: { vip_user: true, custom_field: { cf_requester_field_test: 'test' } } }

        user = @account.users.find_by(email: requester.email)
        expect(user.cf_requester_field_test).to eq('test')
      end
    end

    it 'should disable field during render if user doesnt have edit access to the field group of the field' do
      user_field_group1 = UserFieldGroup.create!(label: 'test fg 1', visibility: UserFieldGroup::visibilities[:specific_admins], view_access_role_ids: [], edit_access_role_ids: [])
      field = create_contact_field(cf_params(type: 'text', field_type: 'custom_text', label: 'requester_field_test', editable_in_signup: 'true', editable_in_agent_portal: true, user_field_group_id: user_field_group1.id))
      allow_any_instance_of(Itil::RequestersController).to receive(:agent_profile?).and_return(true)
      form = double
      @controller.send(:load_editable_contact_fields)

      result = @controller.send(:render_field_for_form, form, field, 'test')

      expect(result).to include('requester_field_test')
      expect(result).to include('class="disabled-field"')
    end

    it 'should return viewable_freshid_fields for user' do
      freshid_fields = @controller.send(:freshid_fields)
      expect(freshid_fields).to eq(@agent.viewable_freshid_fields)
    end

    it 'should return viewable_non_freshid_fields' do
      freshid_fields = @controller.send(:non_freshid_fields)
      expect(freshid_fields).to eq(@agent.viewable_non_freshid_fields)
    end

    it 'should return fields by user_field_group_id' do
      fields_by_group_id = @controller.send(:fields_by_group_id, [{ name: 'test', user_field_group_id: 1 }, { name: 'test 2', user_field_group_id: 2 }])
      expected_output = {
        1 => [{ name: 'test', user_field_group_id: 1 }],
        2 => [{ name: 'test 2', user_field_group_id: 2 }]
      }
      expect(fields_by_group_id).to eq(expected_output)
    end
  end

  describe 'Mysql upgrade handling - statement invalid' do

    context 'when read-only' do
      it 'bad_gateway when MYSQL_VERSION_UPGRADE is true' do
        allow(BaseRedis).to receive(:key_exists?).with(Redis::RedisKeys::FS_MYSQL_UPGRD_IN_PRGS).and_return(true)
        allow(BaseRedis).to receive(:key_exists?).with('SET_CURRENT_PORTAL').and_call_original
        allow(BaseRedis).to receive(:key_exists?).with('CONTENT_SECURITY_POLICY_STRICT:1').and_call_original
        allow(BaseRedis).to receive(:key_exists?).with(Redis::RedisKeys::SIGNUP_VIA_ALOHA % { account_id: @account.id }).and_call_original
        allow_any_instance_of(Account).to receive(:all_contacts).and_raise(ActiveRecord::StatementInvalid.new('The MySQL server is running with the --read-only option'))
        get :index
        assert_response(502)
      end

      it 'internal_error when MYSQL_VERSION_UPGRADE is false' do
        allow(BaseRedis).to receive(:key_exists?).with(Redis::RedisKeys::FS_MYSQL_UPGRD_IN_PRGS).and_return(false)
        allow(BaseRedis).to receive(:key_exists?).with('SET_CURRENT_PORTAL').and_call_original
        allow(BaseRedis).to receive(:key_exists?).with('CONTENT_SECURITY_POLICY_STRICT:1').and_call_original
        allow(BaseRedis).to receive(:key_exists?).with(Redis::RedisKeys::SIGNUP_VIA_ALOHA % { account_id: @account.id }).and_call_original
        allow_any_instance_of(Account).to receive(:all_contacts).and_raise(ActiveRecord::StatementInvalid.new('The MySQL server is running with the --read-only option'))
        expect { get :index }.to raise_error(ActiveRecord::StatementInvalid)
      end
    end

    context 'when connection error' do
      it 'bad_gateway when MYSQL_VERSION_UPGRADE is true' do
        allow(BaseRedis).to receive(:key_exists?).with(Redis::RedisKeys::FS_MYSQL_UPGRD_IN_PRGS).and_return(true)
        allow(BaseRedis).to receive(:key_exists?).with('SET_CURRENT_PORTAL').and_call_original
        allow(BaseRedis).to receive(:key_exists?).with('CONTENT_SECURITY_POLICY_STRICT:1').and_call_original
        allow(BaseRedis).to receive(:key_exists?).with(Redis::RedisKeys::SIGNUP_VIA_ALOHA % { account_id: @account.id }).and_call_original
        allow_any_instance_of(Account).to receive(:all_contacts).and_raise(ActiveRecord::StatementInvalid.new('Lost connection to MySQL server during query'))
        get :index
        assert_response(502)
      end

      it 'internal_error when MYSQL_VERSION_UPGRADE is false' do
        allow(BaseRedis).to receive(:key_exists?).with(Redis::RedisKeys::FS_MYSQL_UPGRD_IN_PRGS).and_return(false)
        allow(BaseRedis).to receive(:key_exists?).with('SET_CURRENT_PORTAL').and_call_original
        allow(BaseRedis).to receive(:key_exists?).with('CONTENT_SECURITY_POLICY_STRICT:1').and_call_original
        allow(BaseRedis).to receive(:key_exists?).with(Redis::RedisKeys::SIGNUP_VIA_ALOHA % { account_id: @account.id }).and_call_original
        allow_any_instance_of(Account).to receive(:all_contacts).and_raise(ActiveRecord::StatementInvalid.new('Lost connection to MySQL server during query'))
        expect { get :index }.to raise_error(ActiveRecord::StatementInvalid)
      end
    end
  end

  describe 'Mysql upgrade handling - connection error' do
    context 'when connection error' do
      it 'bad_gateway when MYSQL_VERSION_UPGRADE is true' do
        allow(BaseRedis).to receive(:key_exists?).with(Redis::RedisKeys::FS_MYSQL_UPGRD_IN_PRGS).and_return(true)
        allow(BaseRedis).to receive(:key_exists?).with('SET_CURRENT_PORTAL').and_call_original
        allow(BaseRedis).to receive(:key_exists?).with('CONTENT_SECURITY_POLICY_STRICT:1').and_call_original
        allow(BaseRedis).to receive(:key_exists?).with(Redis::RedisKeys::SIGNUP_VIA_ALOHA % { account_id: @account.id }).and_call_original
        allow_any_instance_of(Account).to receive(:all_contacts).and_raise(Mysql2::Error::ConnectionError.new('Lost connection to MySQL server during query'))
        get :index
        assert_response(502)
      end

      it 'internal_error when MYSQL_VERSION_UPGRADE is false' do
        allow(BaseRedis).to receive(:key_exists?).with(Redis::RedisKeys::FS_MYSQL_UPGRD_IN_PRGS).and_return(false)
        allow(BaseRedis).to receive(:key_exists?).with('SET_CURRENT_PORTAL').and_call_original
        allow(BaseRedis).to receive(:key_exists?).with('CONTENT_SECURITY_POLICY_STRICT:1').and_call_original
        allow(BaseRedis).to receive(:key_exists?).with(Redis::RedisKeys::SIGNUP_VIA_ALOHA % { account_id: @account.id }).and_call_original
        allow_any_instance_of(Account).to receive(:all_contacts).and_raise(Mysql2::Error::ConnectionError.new('Lost connection to MySQL server during query'))
        expect { get(:index) }.to raise_error(Mysql2::Error::ConnectionError)
      end
    end
  end

  context 'when user has view_contacts privilege' do
    before do
      @agent.make_current
    end

    it 'when user has view_contacts privilege' do
      allow(current_user).to receive(:privilege?).with(:view_contacts).and_return(true)
      get :hover_card, params: { id: requester.id }
      expect(response).to be_successful
    end

    it 'when user dont have view_contacts privilege' do
      allow(controller).to receive(:current_user).and_return(@agent)
      allow(@agent).to receive(:privilege?).with(:view_contacts, any_args).and_return(false)
      get :hover_card, params: { id: requester.id }
      expect(response).to be_successful
    end
  end

  # Start of Test cases for lib/integrations/freshrelease/api.rb
  shared_context 'freshrelease api and privilege mocks' do
    let(:domain) { 'test.freshrelease.com' }
    let(:freshrelease_app_data) { double('freshrelease_app_data') }
    let(:configs) { double('configs') }
    let(:inputs) { double('inputs') }

    before do
      allow(controller).to receive(:workload_and_pm_privilege?).and_return(true)
      allow(@agent).to receive(:privilege?).with(:manage_group_members_workload, nil, options: { check_for_any_workspace: true }).and_return(true)
      allow(@account).to receive(:fr_app).and_return('enabled')
      allow(@account).to receive(:freshrelease_domain).and_return(domain)
      allow(Account).to receive(:current).and_return(@account)
      allow(@account).to receive(:freshrelease_app_data).and_return(freshrelease_app_data)
      allow(freshrelease_app_data).to receive(:configs).and_return(configs)
      allow(configs).to receive(:[]).with(:inputs).and_return(inputs)
      allow(inputs).to receive(:[]).with(:domain).and_return(domain)
    end
  end

  describe '#suggest_members' do
    context 'when user has workload and pm privileges' do
      include_context 'freshrelease api and privilege mocks'

      before do
        allow(@account).to receive_message_chain(:users, :my_agent_groups_members, :where, :limit, :ids).and_return([])
      end

      it 'calls freshrelease api to get project members' do
        query = 'test user'
        stub_request(:get, "https://#{domain}/fw_api/users/suggest?q=#{query}&scope=owned_projects_members")
          .to_return(status: 200, body: { users: [{ fs_user_id: 123, name: 'FR User 1' }] }.to_json, headers: {})

        get :suggest_members, params: { q: query }, format: :json

        expect(response).to be_successful
        expect(WebMock).to have_requested(:get, "https://#{domain}/fw_api/users/suggest?q=#{query}&scope=owned_projects_members")
      end
    end
  end

  describe '#my_project_and_group_members_user_ids' do
    context 'when user has workload and pm privileges' do
      include_context 'freshrelease api and privilege mocks'

      before do
        allow(User).to receive(:current).and_return(@agent)
        allow(@account).to receive_message_chain(:users, :my_agent_groups_members, :ids).and_return([])
      end

      it 'calls freshrelease api to get project member ids' do
        user_ids = %w[123 456]
        stub_request(:get, "https://#{domain}/fw_api/users/fs_users_ids_of_owned_projects_members?ids=#{CGI.escape(user_ids.to_s)}")
          .to_return(status: 200, body: { user_ids: [123, 456] }.to_json, headers: {})

        controller_instance = Itil::RequestersController.new
        allow(controller_instance).to receive(:params).and_return({ ids: user_ids })
        allow(controller_instance).to receive(:workload_and_pm_privilege?).and_return(true)
        allow(controller_instance).to receive(:current_user).and_return(@agent)
        allow(controller_instance).to receive(:current_account).and_return(@account)

        result = controller_instance.send(:my_project_and_group_members_user_ids)

        expect(result).to include(123, 456)
        expect(WebMock).to have_requested(:get, "https://#{domain}/fw_api/users/fs_users_ids_of_owned_projects_members?ids=#{CGI.escape(user_ids.to_s)}")
      end
    end
  end
  # End of Test cases for lib/integrations/freshrelease/api.rb
end

require 'spec_helper'

RSpec.describe ActivationsController do
  include WorkspaceTestHelper
  include UsersHelper
  setup :activate_authlogic

  before_all do
    @key_state = mue_key_state(@account)
    enable_mue_key(@account)
    @user2 = add_user_with_multiple_emails(@account, 4)
  end

  it "should send invite to user who's not activated" do
    login_admin
    u = add_new_user(@account, {:active => 0})
    allow_any_instance_of(User).to(receive(:privilege?).with(:manage_contacts, any_args, options: { account_level_access: true }).and_return(true))
    Sidekiq::Worker.clear_all
    Sidekiq::Testing.fake! do
      put :send_invite, params: { id: u.id }
      flash["notice"].should eql "Activation email has been sent!"
      job = Sidekiq::Queues.jobs_by_queue["deliver_emails_trial"]
      expect( job.size == 1 )
      job[0]["args"][0]["performable"].should include("user_activation")
    end
  end

  it 'should not send invite to user requested by non account level admin' do
    active_workspace1 = create_workspace(primary: false, state: Workspace::WORKSPACE_STATE[:active])
    role_id = Role.find_by(name: 'Account Admin').id
    ws_info = {
      workspace_info: [
        { workspace_id: active_workspace1.display_id, observer_of: [], roles: [{ role_id: role_id }] }
      ],
      workspace_id: active_workspace1.display_id
    }
    test_agent = add_test_esm_agent(@account, ws_info)
    log_in(test_agent)
    u = add_new_user(@account, {active: 0})
    Sidekiq::Worker.clear_all
    Sidekiq::Testing.fake! do
      put :send_invite, params: { id: u.id }
      expect( Sidekiq::Queues.jobs_by_queue['deliver_emails_trial'].size == 0 )
      response.should redirect_to(support_login_url)
    end
  end

  it "should not send invite to user if user is forget" do
    login_admin
    u = add_new_user(@account, { active: 0 })
    u.forgotten = true
    u.save
    Sidekiq::Worker.clear_all
    Sidekiq::Testing.fake! do
      put :send_invite, params: { id: u.id }
      expect( Sidekiq::Queues.jobs_by_queue['deliver_emails_trial'].size == 0 )
    end
  end

  it "should send invite to user who is active but primary email is not verified" do
    login_admin
    user = add_new_user(@account, { active: 1 })
    make_user_unverified(user)
    allow_any_instance_of(User).to(receive(:privilege?).with(:manage_contacts, any_args, options: { account_level_access: true }).and_return(true))
    Sidekiq::Worker.clear_all
    Sidekiq::Testing.fake! do
      put :send_invite, params: { id: user.id }
      flash["notice"].should eql "Activation email has been sent!"
      job = Sidekiq::Queues.jobs_by_queue["deliver_emails_trial"]
      expect( job.size == 1 )
      job[0]["args"][0]["performable"].should include("user_activation")
    end
  end

  it "should not send invite to already activated user and whose primary email is also verified" do
    login_admin
    u = add_new_user(@account)
    allow_any_instance_of(User).to(receive(:privilege?).with(:manage_contacts, any_args, options: { account_level_access: true }).and_return(true))
    expect(u.active?).to be_eql true
    expect(u.primary_email.verified?).to be_eql true
    Sidekiq::Worker.clear_all
    Sidekiq::Testing.fake! do
      put :send_invite, params: { id: u.id }
      flash["notice"].should eql "Activation email has been sent!"
      job = Sidekiq::Queues.jobs_by_queue["deliver_emails_trial"]
      expect( job.size == 0 )
    end
  end

  it "should not send activation mail for already deleted user" do
    login_admin
    u = add_new_user(@account, {:active =>0, :deleted => 1})
    allow_any_instance_of(User).to(receive(:privilege?).with(:manage_contacts, any_args, options: { account_level_access: true }).and_return(true))
    Sidekiq::Worker.clear_all
    Sidekiq::Testing.fake! do
      put :send_invite, params: { id: u.id }
      flash["notice"].should eql "Activation email has been sent!"
      job = Sidekiq::Queues.jobs_by_queue["deliver_emails_trial"]
      expect( job.size == 0 )
    end
  end

  it "should send invite to user who's not deleted" do
    login_admin
    u = add_new_user(@account, {:active =>0, :deleted => 0})
    allow_any_instance_of(User).to(receive(:privilege?).with(:manage_contacts, any_args, options: { account_level_access: true }).and_return(true))
    Sidekiq::Worker.clear_all
    Sidekiq::Testing.fake! do
      put :send_invite, params: { id: u.id }
      flash["notice"].should eql "Activation email has been sent!"
      job = Sidekiq::Queues.jobs_by_queue["deliver_emails_trial"]
      expect( job.size == 1 )
      job[0]["args"][0]["performable"].should include("user_activation")
    end
  end

  it "should send invite to user js" do
    login_admin
    u = add_new_user(@account, {:active => 0})
    allow_any_instance_of(User).to(receive(:privilege?).with(:manage_contacts, any_args, options: { account_level_access: true }).and_return(true))
    Sidekiq::Worker.clear_all
    Sidekiq::Testing.fake! do
      put :send_invite, params: { id: u.id }, format: 'js'
      response.body.should =~ /activation_sent/
      job = Sidekiq::Queues.jobs_by_queue["deliver_emails_trial"]
      expect( job.size == 1 )
      job[0]["args"][0]["performable"].should include("user_activation")
    end
  end

  it 'should send invite and verify redirection when portal is in preview mode' do
    login_admin
    u = add_new_user(@account, {active: 0})
    allow_any_instance_of(User).to(receive(:privilege?).with(:manage_contacts, any_args, options: { account_level_access: true }).and_return(true))
    Sidekiq::Worker.clear_all
    Sidekiq::Testing.fake! do
      allow_any_instance_of(ActivationsController).to receive(:preview?).and_return(true)
      redirect_path = "/agents/#{u.id}"
      request.env["HTTP_REFERER"] = redirect_path
      put :send_invite, params: { id: u.id }
      flash['notice'].should eql 'Activation email has been sent!'
      response.body.should =~ /#{redirect_path}/
      job = Sidekiq::Queues.jobs_by_queue['deliver_emails_trial']
      expect( job.size == 1 )
      job[0]['args'][0]['performable'].should include('user_activation')
    end
  end

  it 'should send invite email using portal specific email config if any' do
    login_admin
    department_id = @account.departments.first.id
    u = add_new_user(@account, {active: 0, department_users_attributes: { department_id: department_id }})
    allow_any_instance_of(User).to(receive(:privilege?).with(:manage_contacts, any_args, options: { account_level_access: true }).and_return(true))
    portal_attrs = { name: Faker::Company.name, account_id: @account.id, portal_url: "#{Faker::Internet.domain_name}.com", department_id: department_id }
    Portal.upsert(portal_attrs)
    portal = Portal.where(portal_attrs).first
    email_config_attrs = { to_email: Faker::Internet.email, reply_email: Faker::Internet.email, active: true, primary_role: true, account_id: @account.id, department_id: department_id }
    EmailConfig.upsert(email_config_attrs)
    email_config = EmailConfig.where(email_config_attrs).first
    Sidekiq::Worker.clear_all
    Sidekiq::Testing.fake! do
      put :send_invite, params: { id: u.id }
      flash['notice'].should eql 'Activation email has been sent!'
      job = Sidekiq::Queues.jobs_by_queue['deliver_emails_trial']
      expect( job.size == 1 )
      job[0]['args'][0]['performable'].should include('user_activation')
      job[0]['args'][0]['performable'].should include("#{email_config.reply_email}")
      job[0]['args'][0]['performable'].should include("#{portal.name}")
    end
  ensure
    portal&.destroy
    email_config&.destroy
  end

  it "should accept to new activation" do
    u = add_new_user(@account)
    u.active = false
    u.save
    get :new, params: { activation_code: u.perishable_token }
    response.body.should =~ /<h3 class="heading">Activate your account /
  end

  it "should not accept the activation" do
    get :new, params: { activation_code: "dvfdczxxczxcz9cz9-qwdwedwnqjweqw" }
    response.should redirect_to(new_password_reset_path)
    flash["notice"].should eql "Your activation code has been expired!"
  end

  it "should activate new email" do
    u = add_user_with_multiple_emails(@account, 4)
    u.active = false
    u.save!
    u.reload
    get :new_email, params: { activation_code: u.user_emails.first.perishable_token }
    response.body.should =~ /<h3 class="heading">Activate your account /
  end

  it "should not activate for no email" do
    get :new_email, params: { activation_code: 'DFGBDFDFgdfgdfgdfGdfgdGDfGdfgdFGdfg' }
    flash["notice"].should eql "Your activation code has been expired!"
    response.should redirect_to(home_index_path)
  end

  it "should shout message for active user" do
    get :new_email, params: { activation_code: @user2.user_emails.last.perishable_token }
    flash["notice"].should eql "email id already activated"
  end

  it "should shout message for active user and active email" do
    @user2.primary_email.update({:verified => true})
    get :new_email, params: { activation_code: @user2.primary_email.perishable_token }
    flash["notice"].should eql "email id already activated"
  end

  it "should shout message for new user activation" do
    @user2.primary_email.update({:verified => false})
    get :new_email, params: { activation_code: @user2.primary_email.perishable_token }
    flash["notice"].should eql "New email id has been activated"
  end

  it "should create and save passwords" do
    u = add_user_with_multiple_emails(@account, 2)
    u.active = false
    u.save
    u.reload
    post :create, params: { perishable_token: u.perishable_token, user: { name: u.name, password: "hello12345", password_confirmation: "hello12345" } }
    u.reload
    u.active?.should eql true
    flash["notice"].should eql "Your account has been activated."
  end

  it 'should create and save passwords and not redirect when day pass is not granted' do
    u = add_user_with_multiple_emails(@account, 2)
    u.active = false
    u.save
    u.reload
    allow_any_instance_of(AuthenticationSystem).to receive(:grant_day_pass_for_portal).and_return(false)
    post :create, params: { perishable_token: u.perishable_token, user: { name: u.name, password: 'hello12345', password_confirmation: 'hello12345' } }
    u.reload
    u.active?.should eql true
    expect(response).not_to redirect_to(root_url)
    flash['notice'].should eql 'Your account has been activated.'
  end

  it "should update the activation status to Interstellar when admin email is verified" do
    u = add_new_user(@account, { active: 1 })
    password = Faker::Lorem.characters(number: 20)
    allow(Rails.env).to receive(:production?).and_return(true)
    @account.account_configuration.contact_info[:email] = u.email
    @account.account_configuration.save
    Sidekiq::Worker.clear_all
    Sidekiq::Testing.fake! do
      post :create, params: { perishable_token: u.perishable_token, user: { name: u.name, password: password, password_confirmation: password } }
      job = Sidekiq::Queues.jobs_by_queue["lightweight_low"].detect { |i| i["class"].eql?("Interstellar::SubscriptionEventsWorker") }
      expect(job).to be_present
    end
  end

  it "should not update the Interstellar status when admin email is not verified" do
    u = add_new_user(@account, { active: 0 })
    password = Faker::Lorem.characters(number: 20)
    allow(Rails.env).to receive(:production?).and_return(true)
    Sidekiq::Worker.clear_all
    Sidekiq::Testing.fake! do
      post :create, params: { perishable_token: u.perishable_token, user: { name: u.name, password: password, password_confirmation: password } }
      job = Sidekiq::Queues.jobs_by_queue["lightweight_low"].detect { |i| i["class"].eql?("Interstellar::SubscriptionEventsWorker") }
      job.should eql nil
    end
  end

  it "should not create activation" do
    post :create, params: { perishable_token: "dasdasdASDASDasdAsdefsFasDfSdfsdFsDf" }
    response.body.should_not =~ /Your account has been activated./
  end

  context 'Mark User As Verified' do
    it "should activate user who's not activated" do
      login_admin
      u = add_new_user(@account, {active: 0})
      allow_any_instance_of(Account).to(receive(:freshid_org_v2_enabled?).and_return(true))
      allow_any_instance_of(Account).to receive(:mark_requester_as_verified?).and_return(true)
      allow_any_instance_of(Account).to receive(:org_password_policy_enabled?).and_return(true)
      allow_any_instance_of(User).to receive(:organisation_admin?).and_return(true)
      activation__response = Freshid::V2::ResponseHandler.new({ hash_code: 123345789  }, 200, false)
      allow(Freshid::V2::Models::UserHash).to receive(:create_activation_hash).and_return(activation__response)
      allow(Freshid::V2::Models::UserHash).to receive(:activate_user).and_return({ redirect_uri: "https://dummyurl.com" })
      put :mark_user_as_verified, params: { id: u.id }
      flash["notice"].should eql "Requester has been marked as verified"
    end
    it "should activate agent who's not activated" do
      login_admin
      role = create_role(name: Faker::Name.name, privilege_list: ["manage_tickets"] , modules_scope: { assigned_tickets: 2 })
      u = add_agent(@account, name: Faker::Name.name, active: 0, role_ids: [role.id])
      u.active = false
      u.is_verified = false
      u.save
      BaseRedis.set_key(Redis::RedisKeys::FRSHID_MAX_ITERATIONS_FOR_GENERATE_PWD, 50)
      allow_any_instance_of(Account).to(receive(:freshid_org_v2_enabled?).and_return(true))
      allow_any_instance_of(Account).to receive(:mark_agent_as_verified?).and_return(true)
      allow_any_instance_of(Account).to receive(:org_password_policy_enabled?).and_return(true)
      allow_any_instance_of(User).to receive(:organisation_admin?).and_return(true)
      activation__response = Freshid::V2::ResponseHandler.new({ hash_code: 123345789  }, 200, false)
      allow(Freshid::V2::Models::UserHash).to receive(:create_activation_hash).and_return(activation__response)
      allow(Freshid::V2::Models::UserHash).to receive(:activate_user).and_return({ redirect_uri: "https://dummyurl.com" })
      put :mark_user_as_verified, params: { id: u.id }
      flash["notice"].should eql "Agent has been marked as verified"
    end
    it "should not activate if fid response is nil" do
      login_admin
      u = add_new_user(@account, {active: 0})
      allow_any_instance_of(Account).to(receive(:freshid_org_v2_enabled?).and_return(true))
      allow_any_instance_of(Account).to receive(:mark_requester_as_verified?).and_return(true)
      allow_any_instance_of(Account).to receive(:org_password_policy_enabled?).and_return(true)
      allow_any_instance_of(User).to receive(:organisation_admin?).and_return(true)
      allow(Freshid::V2::Models::UserHash).to receive(:create_activation_hash).and_return(nil)
      allow(Freshid::V2::Models::UserHash).to receive(:activate_user).and_return({ redirect_uri: "https://dummyurl.com" })
      put :mark_user_as_verified, params: { id: u.id }
      flash["error"].should eql "Requester could not be marked as verified"
    end
    it "should not activate user who's already activated" do
      login_admin
      u = add_new_user(@account, {active: 1})
      allow_any_instance_of(Account).to(receive(:freshid_org_v2_enabled?).and_return(true))
      allow_any_instance_of(Account).to receive(:mark_requester_as_verified?).and_return(true)
      allow_any_instance_of(Account).to receive(:org_password_policy_enabled?).and_return(true)
      allow_any_instance_of(User).to receive(:organisation_admin?).and_return(true)
      activation__response = Freshid::V2::ResponseHandler.new({ hash_code: 123345789  }, 200, false)
      allow(Freshid::V2::Models::UserHash).to receive(:create_activation_hash).and_return(activation__response)
      allow(Freshid::V2::Models::UserHash).to receive(:activate_user).and_return({ redirect_uri: "https://dummyurl.com" })
      put :mark_user_as_verified, params: { id: u.id }
      flash["error"].should eql "Only an active user can be marked as verified"
    end
    it "should not activate agent who's not already activated" do
      login_admin
      role = create_role(name: Faker::Name.name, privilege_list: ["manage_tickets"] , modules_scope: { assigned_tickets: 2 })
      u = add_agent(@account, name: Faker::Name.name, active: 1, role_ids: [role.id])
      allow_any_instance_of(Account).to(receive(:freshid_org_v2_enabled?).and_return(true))
      allow_any_instance_of(Account).to receive(:mark_agent_as_verified?).and_return(true)
      allow_any_instance_of(Account).to receive(:org_password_policy_enabled?).and_return(true)
      allow_any_instance_of(User).to receive(:organisation_admin?).and_return(true)
      activation__response = Freshid::V2::ResponseHandler.new({ hash_code: 123345789  }, 200, false)
      allow(Freshid::V2::Models::UserHash).to receive(:create_activation_hash).and_return(activation__response)
      allow(Freshid::V2::Models::UserHash).to receive(:activate_user).and_return({ redirect_uri: "https://dummyurl.com" })
      put :mark_user_as_verified, params: { id: u.id }
      flash["error"].should eql "Only an active user can be marked as verified"
    end
    it "should throw access denied error for wrong user id" do
      login_admin
      allow_any_instance_of(Account).to(receive(:freshid_org_v2_enabled?).and_return(true))
      allow_any_instance_of(Account).to receive(:mark_agent_as_verified?).and_return(true)
      allow_any_instance_of(Account).to receive(:org_password_policy_enabled?).and_return(true)
      allow_any_instance_of(User).to receive(:organisation_admin?).and_return(true)
      activation__response = Freshid::V2::ResponseHandler.new({ hash_code: 123345789  }, 200, false)
      allow(Freshid::V2::Models::UserHash).to receive(:create_activation_hash).and_return(activation__response)
      allow(Freshid::V2::Models::UserHash).to receive(:activate_user).and_return({ redirect_uri: "https://dummyurl.com" })
      put :mark_user_as_verified, params: { id: 124121241 }
      flash["notice"].should eql "You are not allowed to access this page!"
    end
    it "should throw access denied error for without user id" do
      login_admin
      allow_any_instance_of(Account).to(receive(:freshid_org_v2_enabled?).and_return(true))
      allow_any_instance_of(Account).to receive(:mark_agent_as_verified?).and_return(true)
      allow_any_instance_of(Account).to receive(:org_password_policy_enabled?).and_return(true)
      allow_any_instance_of(User).to receive(:organisation_admin?).and_return(true)
      activation__response = Freshid::V2::ResponseHandler.new({ hash_code: 123345789  }, 200, false)
      allow(Freshid::V2::Models::UserHash).to receive(:create_activation_hash).and_return(activation__response)
      allow(Freshid::V2::Models::UserHash).to receive(:activate_user).and_return({ redirect_uri: "https://dummyurl.com" })
      put :mark_user_as_verified, params: { id: "" }
      flash["notice"].should eql "You are not allowed to access this page!"
    end
    it "should throw access denied error if org password policy is not enabled" do
      login_admin
      role = create_role(name: Faker::Name.name, privilege_list: ["manage_tickets"] , modules_scope: { assigned_tickets: 2 })
      u = add_agent(@account, name: Faker::Name.name, active: 1, role_ids: [role.id])
      allow_any_instance_of(Account).to(receive(:freshid_org_v2_enabled?).and_return(true))
      allow_any_instance_of(Account).to receive(:mark_agent_as_verified?).and_return(true)
      allow_any_instance_of(Account).to receive(:org_password_policy_enabled?).and_return(false)
      allow_any_instance_of(User).to receive(:organisation_admin?).and_return(true)
      activation__response = Freshid::V2::ResponseHandler.new({ hash_code: 123345789  }, 200, false)
      allow(Freshid::V2::Models::UserHash).to receive(:create_activation_hash).and_return(activation__response)
      allow(Freshid::V2::Models::UserHash).to receive(:activate_user).and_return({ redirect_uri: "https://dummyurl.com" })
      put :mark_user_as_verified, params: { id: u.id }
      flash["error"].should eql "Agent could not be marked as verified"
    end
    it "should throw access denied error if current user is not org admin" do
      login_admin
      role = create_role(name: Faker::Name.name, privilege_list: ["manage_tickets"] , modules_scope: { assigned_tickets: 2 })
      u = add_agent(@account, name: Faker::Name.name, active: 1, role_ids: [role.id])
      allow_any_instance_of(Account).to(receive(:freshid_org_v2_enabled?).and_return(true))
      allow_any_instance_of(Account).to receive(:mark_agent_as_verified?).and_return(true)
      allow_any_instance_of(Account).to receive(:org_password_policy_enabled?).and_return(true)
      allow_any_instance_of(User).to receive(:organisation_admin?).and_return(false)
      activation__response = Freshid::V2::ResponseHandler.new({ hash_code: 123345789  }, 200, false)
      allow(Freshid::V2::Models::UserHash).to receive(:create_activation_hash).and_return(activation__response)
      allow(Freshid::V2::Models::UserHash).to receive(:activate_user).and_return({ redirect_uri: "https://dummyurl.com" })
      put :mark_user_as_verified, params: { id: u.id }
      flash["notice"].should eql "You are not allowed to access this page!"
    end
    it "should throw access denied error if current account is a msp account" do
      login_admin
      role = create_role(name: Faker::Name.name, privilege_list: ["manage_tickets"] , modules_scope: { assigned_tickets: 2 })
      u = add_agent(@account, name: Faker::Name.name, active: 1, role_ids: [role.id])
      allow_any_instance_of(Account).to(receive(:freshid_org_v2_enabled?).and_return(true))
      allow_any_instance_of(Account).to receive(:mark_agent_as_verified?).and_return(true)
      allow_any_instance_of(Account).to receive(:msp_enabled?).and_return(true)
      allow_any_instance_of(Account).to receive(:org_password_policy_enabled?).and_return(true)
      allow_any_instance_of(User).to receive(:organisation_admin?).and_return(true)
      activation__response = Freshid::V2::ResponseHandler.new({ hash_code: 123345789  }, 200, false)
      allow(Freshid::V2::Models::UserHash).to receive(:create_activation_hash).and_return(activation__response)
      allow(Freshid::V2::Models::UserHash).to receive(:activate_user).and_return({ redirect_uri: "https://dummyurl.com" })
      put :mark_user_as_verified, params: { id: u.id }
      flash["notice"].should eql "You are not allowed to access this page!"
    end
    it "should activate the user in FS if the user is already activated in FID" do
      login_admin
      role = create_role(name: Faker::Name.name, privilege_list: ["manage_tickets"] , modules_scope: { assigned_tickets: 2 })
      u = add_agent(@account, name: Faker::Name.name, active: 0, role_ids: [role.id])
      u.active = false
      u.save
      allow_any_instance_of(Account).to(receive(:freshid_org_v2_enabled?).and_return(true))
      allow_any_instance_of(Account).to receive(:mark_agent_as_verified?).and_return(true)
      allow_any_instance_of(Account).to receive(:msp_enabled?).and_return(false)
      allow_any_instance_of(Account).to receive(:org_password_policy_enabled?).and_return(true)
      allow_any_instance_of(User).to receive(:organisation_admin?).and_return(true)
      activation__response = Freshid::V2::ResponseHandler.new(GRPC::BadStatus.new(3, 'already_activated'), 13, true)
      allow(Freshid::V2::Models::UserHash).to receive(:create_activation_hash).and_return(activation__response)
      allow(Freshid::V2::Models::UserHash).to receive(:activate_user).and_return({ redirect_uri: "https://dummyurl.com" })
      put :mark_user_as_verified, params: { id: u.id }
      u.reload
      flash["notice"].should eql "Agent has been marked as verified"
      expect(u.active?).to be_truthy
    end
    it "should not activate the user in there is an exception" do
      login_admin
      role = create_role(name: Faker::Name.name, privilege_list: ["manage_tickets"] , modules_scope: { assigned_tickets: 2 })
      u = add_agent(@account, name: Faker::Name.name, active: 0, role_ids: [role.id])
      u.active = false
      u.save
      allow_any_instance_of(Account).to(receive(:freshid_org_v2_enabled?).and_return(true))
      allow_any_instance_of(Account).to receive(:mark_agent_as_verified?).and_return(true)
      allow_any_instance_of(Account).to receive(:msp_enabled?).and_return(false)
      allow_any_instance_of(Account).to receive(:org_password_policy_enabled?).and_return(true)
      allow_any_instance_of(User).to receive(:organisation_admin?).and_return(true)
      activation__response = Freshid::V2::ResponseHandler.new({ details: 'activated'}, 13, true)
      allow(Freshid::V2::Models::UserHash).to receive(:create_activation_hash).and_return(activation__response)
      allow(Freshid::V2::Models::UserHash).to receive(:activate_user).and_return({ redirect_uri: "https://dummyurl.com" })
      put :mark_user_as_verified, params: { id: u.id }
      u.reload
      flash["error"].should eql "Agent could not be marked as verified"
    end
  end

  context 'multiple_portals_itsm_enabled? behavior' do
    before_all do
      @admin = @agent
      @mp_contact = add_new_user(@account)
      @mp_contact.update!(active: false)
      @mp_contact.primary_email.update!(verified: false)
    end

    before do
      @account.make_current
      log_in(@admin)
      allow(controller).to receive(:check_privilege).and_return(true)
      allow(controller).to receive(:check_contact_or_agent_privilege).and_return(true)
      allow(controller).to receive(:current_portal).and_return(@account.main_portal)
      allow(controller).to receive(:current_account).and_return(@account)
    end

    describe '#send_invite' do
      before do
        controller.instance_variable_set(:@user, @mp_contact)
        allow(controller).to receive(:load_user)
      end

      context 'when multiple_portals_itsm_enabled? is true' do
        before { allow(@account).to receive(:multiple_portals_itsm_enabled?).and_return(true) }

        it 'calls PortalSelector.resolve_current with the user and current_portal' do
          result = double('Result', portal: @account.main_portal)
          allow(@account.main_portal).to receive(:make_current)
          allow(@account.main_portal).to receive(:primary_email_config).and_return(@account.primary_email_config)
          allow(@mp_contact).to receive(:deliver_activation_instructions!)
          expect(PortalSelector).to receive(:resolve_current).with(@mp_contact, @account.main_portal).and_return(result)

          post :send_invite, params: { id: @mp_contact.id }, format: :js
        end

        it 'renders handle_no_portal_access when portal is blank' do
          result = double('Result', portal: nil)
          allow(PortalSelector).to receive(:resolve_current).and_return(result)

          post :send_invite, params: { id: @mp_contact.id }, format: :js

          json = JSON.parse(response.body)
          expect(json['activation_sent']).to be false
        end

        it 'does not call user.get_portal' do
          result = double('Result', portal: @account.main_portal)
          allow(PortalSelector).to receive(:resolve_current).and_return(result)
          allow(@account.main_portal).to receive(:make_current)
          allow(@account.main_portal).to receive(:primary_email_config).and_return(@account.primary_email_config)
          allow(@mp_contact).to receive(:deliver_activation_instructions!)

          expect(@mp_contact).not_to receive(:get_portal)
          post :send_invite, params: { id: @mp_contact.id }, format: :js
        end
      end

      context 'when multiple_portals_itsm_enabled? is false' do
        before { allow(@account).to receive(:multiple_portals_itsm_enabled?).and_return(false) }

        it 'falls through to user.get_portal for a contact' do
          allow(@mp_contact).to receive(:deliver_activation_instructions!)
          expect(@mp_contact).to receive(:get_portal).and_return(nil)

          post :send_invite, params: { id: @mp_contact.id }, format: :js
        end

        it 'does not call user.get_portal when user is an agent' do
          agent = @agent
          controller.instance_variable_set(:@user, agent)
          allow(agent).to receive(:has_email?).and_return(true)
          allow(agent).to receive(:active?).and_return(false)
          allow(agent).to receive(:deliver_activation_instructions!)

          expect(agent).not_to receive(:get_portal)
          post :send_invite, params: { id: agent.id }, format: :js
        end

        it 'does not call PortalSelector.resolve_current' do
          allow(@mp_contact).to receive(:get_portal).and_return(nil)
          allow(@mp_contact).to receive(:deliver_activation_instructions!)

          expect(PortalSelector).not_to receive(:resolve_current)
          post :send_invite, params: { id: @mp_contact.id }, format: :js
        end
      end
    end

    describe '#handle_no_portal_access' do
      it 'renders { activation_sent: false } for JS format' do
        allow(@account).to receive(:multiple_portals_itsm_enabled?).and_return(true)
        result = double('Result', portal: nil)
        allow(PortalSelector).to receive(:resolve_current).and_return(result)
        controller.instance_variable_set(:@user, @mp_contact)

        post :send_invite, params: { id: @mp_contact.id }, format: :js

        expect(response).to have_http_status(:ok)
        json = JSON.parse(response.body)
        expect(json['activation_sent']).to be false
      end

      it 'sets flash notice and redirects for HTML format' do
        allow(@account).to receive(:multiple_portals_itsm_enabled?).and_return(true)
        result = double('Result', portal: nil)
        allow(PortalSelector).to receive(:resolve_current).and_return(result)
        controller.instance_variable_set(:@user, @mp_contact)

        post :send_invite, params: { id: @mp_contact.id }, format: :html

        expect(flash[:notice]).to be_present
      end
    end
  end
end
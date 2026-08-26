require 'spec_helper'

RSpec.describe UserSessionsController do
  include ContactFieldsHelper

  setup :activate_authlogic

  before_all do
    @deleted_user = add_new_user(@account, {:deleted => true})
    @user = add_new_user(@account)
    @new_agent = add_agent(@account, {role_ids: ["#{@account.roles.find_by(name: 'Account Admin')&.id}"]})
    @new_agent.password = "test1234"
    @new_agent.save!
    @new_agent.reload
  end

  before(:each) do
    @account.remove_freshid_key
    @new_agent.reload
  end

  context "sso disabled cases" do

    before(:each) do
      @account.main_portal.update_column(:sso_enabled, 0)
      @account.main_portal.update_column(:sso_options, nil)
    end

    it "should redirect to portal login by default" do
      get :new
      expect(response).to redirect_to "/support/login"
    end

    it "should login successfully" do
      allow_any_instance_of(ActionController::TestRequest).to receive(:path).and_return('/login/normal')
      get :new
      expect(assigns(:user_session)).to be_an_instance_of(UserSession)
      expect(response).to be_successful
    end

    it "should configure sso url" do
      post :saml_login
      expect(flash[:notice]).to match("#{I18n.t('admin.security.index.multiple_sso_login_warning')}")
      expect(response).to redirect_to "/"
    end
  end

  context "sso enabled cases" do

    before(:each) do
      @account.main_portal.update_column(:sso_enabled, 1)
      @account.main_portal.update_column(:sso_options, '{"sso_type":"2","login_url":"https://testsamlfd.onelogin.com","logout_url":"https://testsamlfd.onelogout.com","cert_fingerprint":"40:1E:43:1E:8E:05:65:D0:AA:8F:C8:9A:94:9D:98:E3:A8:1C:AD:3C:52:BF:B3:61:29:B7:E2:AD:9A:28:3E:34"}')
    end

    before(:each) do
      controller.send("current_portal").reload
    end

    it "show: should redirect to login" do
      get :show
      expect(response).to redirect_to "/login"
    end

    it "should redirect to sso login page if sso enabled" do
      get :new
      expect(response.body).to match("https:\/\/testsamlfd.onelogin.com")
    end

    it "should fail to login for invalid saml response" do
      # hardcoding the UTF-8 string to avoid ArgumentError: invalid byte sequence in UTF-8 exception
      post :saml_login, params: { SAMLResponse: '92c02a63453877c8effaad5c198bce57a5f3f58b' }
      expect(flash[:error]).to match("#{I18n.t(:'flash.login.failed')}")
    end

    it "should login successfully" do
      allow(controller).to receive(:validate_saml_response).and_return(SsoUtil::SAMLResponse.new(true, @user.email, nil, {firstName: @user.first_name, lastName: @user.last_name, phone: @user.phone}))
      # hardcoding the UTF-8 string to avoid ArgumentError: invalid byte sequence in UTF-8 exception
      post :saml_login, params: { SAMLResponse: '92c02a63453877c8effaad5c198bce57a5f3f58b' }
      expect(assigns(:current_user_session)).to be_an_instance_of(UserSession)
      expect(flash[:notice]).to match("#{I18n.t(:'flash.login.success')}")
    end

    it "should login and escape HTML characters in jobTitle, department & address" do
      # Avoid nil `fields` / flexifield setup when memcache/form chain returns incomplete department form in test
      allow_any_instance_of(DepartmentForm).to receive(:include_fields) { |df| df }
      allow(controller).to receive(:validate_saml_response).and_return(SsoUtil::SAMLResponse.new(true, @user.email, nil, {firstName: @user.first_name, lastName: @user.last_name, phone: @user.phone, jobTitle: 'IT Business Analyst Europe &amp; Africa', address: 'ABC &amp; Co., Chennai.', department: 'Sales &amp; Development'}))
      # hardcoding the UTF-8 string to avoid ArgumentError: invalid byte sequence in UTF-8 exception
      post :saml_login, params: { SAMLResponse: '92c02a63453877c8effaad5c198bce57a5f3f58b' }
      expect(assigns(:current_user_session)).to be_an_instance_of(UserSession)
      expect(flash[:notice]).to match("#{I18n.t(:'flash.login.success')}")
      @user.reload
      expect(@user.address).to be_eql('ABC & Co., Chennai.')
      expect(@user.job_title).to be_eql('IT Business Analyst Europe & Africa')
      expect(@user.departments.find_by(name: 'Sales & Development')).to be_an_instance_of(Itil::Department)
    end

    it "should login successfully and update custom fields for proper values" do
      # create some custom fields for contact
      cf_number = create_contact_field(cf_params({ :type=>"number", :field_type=>"custom_number", :label=>"number custom"}))
      allow(controller).to receive(:validate_saml_response).and_return(SsoUtil::SAMLResponse.new(true, @user.email, nil, {firstName: @user.first_name, lastName: @user.last_name, custom_fields: {"number_custom" => "12345"} } ))
      # hardcoding the UTF-8 string to avoid ArgumentError: invalid byte sequence in UTF-8 exception
      post :saml_login, params: { SAMLResponse: '92c02a63453877c8effaad5c198bce57a5f3f58b' }
      expect(assigns(:current_user_session)).to be_an_instance_of(UserSession)
      expect(flash[:notice]).to match("#{I18n.t(:'flash.login.success')}")
      expect(@user.flexifield.reload.send("#{cf_number.column_name}")).to be_eql(12345)
    end

    it "should be failed to log in for invalid custom field values" do
      # create some custom fields for contact
      cf_date = create_contact_field(cf_params({ :type=>"date", :field_type=>"custom_date", :label=>"date custom"}))
      allow(controller).to receive(:validate_saml_response).and_return(SsoUtil::SAMLResponse.new(true, @user.email, nil, {firstName: @user.first_name, lastName: @user.last_name, custom_fields: {"date_custom" => "12345"} } ))
      # hardcoding the UTF-8 string to avoid ArgumentError: invalid byte sequence in UTF-8 exception
      post :saml_login, params: { SAMLResponse: '92c02a63453877c8effaad5c198bce57a5f3f58b' }
      expect(flash[:error]).to match(I18n.t(:'flash.login.failed') + " - #{I18n.t("flash.login.invalid_field_value", data_type: 'Date' , field_name: "date_custom" , value: "12345" )} ")
    end

    it "should throw validation error when hash param is not available" do
      post :sso_login, params: { email: @deleted_user.email, name: @deleted_user.name}
      expect(flash[:notice]).to match("#{I18n.t(:'flash.login.sso.expected_params')}")
    end

    it "should throw validation error when timestamp is invalid" do
      post :sso_login, params: { hash: Digest::MD5.hexdigest("#{@deleted_user.name}#{@account.main_portal.shared_secret}#{@deleted_user.email}"), email: @deleted_user.email, name: @deleted_user.name, timestamp: Time.now-100000}
      expect(flash[:notice]).to match("#{I18n.t(:'flash.login.sso.invalid_time_entry')}")
    end

    it "should redirect to login page for deleted user" do
      post :sso_login, params: { hash: Digest::MD5.hexdigest("#{@deleted_user.name}#{@account.main_portal.shared_secret}#{@deleted_user.email}"), email: @deleted_user.email, name: @deleted_user.name}
      expect(flash[:error]).to match("#{I18n.t(:'flash.login.deleted_user')}")
    end

    it "should redirect to login page when hash param value doesn't match" do
      post :sso_login, params: { hash: Digest::MD5.hexdigest("invalid"), email: @deleted_user.email, name: @deleted_user.name}
      expect(flash[:error]).to match("#{I18n.t(:'flash.login.failed')}")
    end

    it "should redirect to login page when hash param already used" do
      post :sso_login, params: { hash: Digest::MD5.hexdigest("#{@user.name}#{@account.main_portal.shared_secret}#{@user.email}"), email: @user.email, name: @user.name, first_name: @user.first_name, last_name: @user.last_name, phone: @user.phone}
      post :sso_login, params: { hash: Digest::MD5.hexdigest("#{@user.name}#{@account.main_portal.shared_secret}#{@user.email}"), email: @user.email, name: @user.name, first_name: @user.first_name, last_name: @user.last_name, phone: @user.phone, timestamp: Time.now.utc.to_i}
      expect(flash[:notice]).to match("#{I18n.t(:'flash.login.sso.hash_usage_limit')}")
    end

    it "should redirect to login page when day passes not available" do
      email = Faker::Internet.email
      name = Faker::Name.name
      allow(controller).to receive(:grant_day_pass_for_portal).and_return(false)
      post :sso_login, params: { hash: Digest::MD5.hexdigest("#{name}#{@account.main_portal.shared_secret}#{email}"), email: email, name: name, time_zone: 'Chennai', language: 'en' }
      expect(response).to redirect_to '/login/normal'
    end

    it "should login successfully" do
      @user = add_new_user(@account)
      post :sso_login, params: { hash: Digest::MD5.hexdigest("#{@user.name}#{@account.main_portal.shared_secret}#{@user.email}"), email: @user.email, name: @user.name, first_name: @user.first_name, last_name: @user.last_name, phone: @user.phone}
      expect(session["user_credentials_id"]).to be_eql(@user.id)
      expect(response).to redirect_to "/"
    end

    it "should login successfully with timestamp value provided" do
      post :sso_login, params: { hash: OpenSSL::HMAC.hexdigest(OpenSSL::Digest.new('MD5'),@account.main_portal.shared_secret,"#{@user.name}#{@account.main_portal.shared_secret}#{@user.email}#{Time.now.utc.to_i}"), email: @user.email, name: @user.name, first_name: @user.first_name, last_name: @user.last_name, phone: @user.phone, timestamp: Time.now.utc.to_i}
      expect(session["user_credentials_id"]).to be_eql(@user.id)
      expect(response).to redirect_to "/"
    end

    it "should fail to login when failed to save session" do
      allow_any_instance_of(UserSession).to receive(:save).and_return(false)
      post :sso_login, params: { hash: Digest::MD5.hexdigest("#{@user.name}#{@account.main_portal.shared_secret}#{@user.email}"), email: @user.email, name: @user.name, first_name: @user.first_name, last_name: @user.last_name, phone: @user.phone}
      expect(flash[:error]).to match("#{I18n.t(:'flash.login.failed')}")
    end

    it "should fail login with error message - password incorrect" do
      allow_any_instance_of(User).to receive(:valid_freshid_password?).and_return(false)
      allow_any_instance_of(UserSessionsController).to receive(:is_native_mobile?).and_return(true)
      stub_request(:any, /freshidtest.local.dev/).to_rack(FakeFreshid)
      allow_any_instance_of(Account).to receive(:freshid_integration_enabled?).and_return(true)
      post :create, params: { format: "nmobile",  user_session: { email: @new_agent.email } }
      JSON.parse(response.body)["message"].should include(I18n.t('mobile.home.password_expired_error').to_s)
    end

    it "should logout a user" do
      log_in(@new_agent)
      Sidekiq::Testing.inline! do
        post :destroy
      end
      expect(response).to redirect_to "https:\/\/testsamlfd.onelogout.com"
      expect(session["user_credentials_id"]).to be_nil
    end

    it 'should enqueue worker to delete surveyserv user session' do
      allow_any_instance_of(Csat::Proxy).to receive(:call).and_return(Struct.new(:status).new(200))
      allow_any_instance_of(Account).to receive(:csat_survey_serv?).and_return(true)
      allow(SidekiqWorker).to receive(:enqueue)
      log_in(@new_agent)
      Sidekiq::Testing.inline! do
        post :destroy
      end
      expect(SidekiqWorker).to have_received(:enqueue).with(
        Csat::TenantWorker,
        hash_including(action: :delete_user_session, account_id: Account.current.id, user_id: User.current.id)
      )
      expect(response).to redirect_to('https://testsamlfd.onelogout.com')
    end

    it 'should not enqueue worker if current user is nil' do
      log_in(@new_agent)
      allow(User).to receive(:current).and_return(nil)
      allow_any_instance_of(Account).to receive(:csat_survey_serv?).and_return(true)
      allow(SidekiqWorker).to receive(:enqueue).and_call_original
      Sidekiq::Testing.inline! do
        post :destroy
      end
      expect(SidekiqWorker).not_to have_received(:enqueue).with(Csat::TenantWorker, anything)
    end

    it 'should not enqueue worker if csat survey serv is not enabled' do
      log_in(@new_agent)
      allow_any_instance_of(Account).to receive(:csat_survey_serv?).and_return(false)
      allow(SidekiqWorker).to receive(:enqueue).and_call_original
      Sidekiq::Testing.inline! do
        post :destroy
      end
      expect(SidekiqWorker).not_to have_received(:enqueue).with(Csat::TenantWorker, anything)
    end

    it 'should not enqueue worker if current account is nil' do
      log_in(@new_agent)
      allow(Account).to receive(:current).and_return(nil)
      # UserSession#active_status calls Account.current.signup_via_aloha?; stub avoids NoMethodError when current is nil
      allow_any_instance_of(UserSession).to receive(:active_status).and_return(true)
      allow(SidekiqWorker).to receive(:enqueue).and_call_original
      Sidekiq::Testing.inline! do
        post :destroy
      end
      expect(SidekiqWorker).not_to have_received(:enqueue).with(Csat::TenantWorker, anything)
    end

    it 'should not enqueue worker if current account is not nil' do
      log_in(@new_agent)
      allow(SidekiqWorker).to receive(:enqueue).and_call_original
      Sidekiq::Testing.inline! do
        post :destroy
      end
      expect(SidekiqWorker).not_to have_received(:enqueue).with(Csat::TenantWorker, anything)
    end

    it 'should not enqueue worker if csat survey serv is not enabled' do
      log_in(@new_agent)
      allow_any_instance_of(Account).to receive(:csat_survey_serv?).and_return(false)
      allow(SidekiqWorker).to receive(:enqueue).and_call_original
      Sidekiq::Testing.inline! do
        post :destroy
      end
      expect(SidekiqWorker).not_to have_received(:enqueue).with(Csat::TenantWorker, anything)
    end

    it 'should not enqueue worker if both current user and account are nil' do
      log_in(@new_agent)
      allow(Account).to receive(:current).and_return(nil)
      allow_any_instance_of(UserSession).to receive(:active_status).and_return(true)
      allow(User).to receive(:current).and_return(nil)
      allow(SidekiqWorker).to receive(:enqueue).and_call_original
      Sidekiq::Testing.inline! do
        post :destroy
      end
      expect(SidekiqWorker).not_to have_received(:enqueue).with(Csat::TenantWorker, anything)
    end

    it 'should not enqueue worker if account is present but both user and csat survey serv are nil/disabled' do
      log_in(@new_agent)
      allow(User).to receive(:current).and_return(nil)
      allow_any_instance_of(Account).to receive(:csat_survey_serv?).and_return(false)
      allow(SidekiqWorker).to receive(:enqueue).and_call_original
      Sidekiq::Testing.inline! do
        post :destroy
      end
      expect(SidekiqWorker).not_to have_received(:enqueue).with(Csat::TenantWorker, anything)
    end

    it 'should not enqueue worker if user is present but both account and csat survey serv are nil/disabled' do
      log_in(@new_agent)
      allow(Account).to receive(:current).and_return(nil)
      allow_any_instance_of(UserSession).to receive(:active_status).and_return(true)
      allow_any_instance_of(Account).to receive(:csat_survey_serv?).and_return(false)
      allow(SidekiqWorker).to receive(:enqueue).and_call_original
      Sidekiq::Testing.inline! do
        post :destroy
      end
      expect(SidekiqWorker).not_to have_received(:enqueue).with(Csat::TenantWorker, anything)
    end

    it 'should not enqueue worker if both current user and account are nil and csat survey serv is disabled' do
      log_in(@new_agent)
      allow(Account).to receive(:current).and_return(nil)
      allow_any_instance_of(UserSession).to receive(:active_status).and_return(true)
      allow(User).to receive(:current).and_return(nil)
      allow_any_instance_of(Account).to receive(:csat_survey_serv?).and_return(false)
      allow(SidekiqWorker).to receive(:enqueue).and_call_original
      Sidekiq::Testing.inline! do
        post :destroy
      end
      expect(SidekiqWorker).not_to have_received(:enqueue).with(Csat::TenantWorker, anything)
    end
  end

  it 'should create user_session successfully' do
    allow(controller).to receive(:grant_day_pass_for_portal).and_return(true)
    allow(controller).to receive(:is_native_mobile?).and_return(false)
    post :create, params: { user_session: { email: @new_agent.email, password: "test1234" } }
    expect(session["user_credentials_id"]).to be_eql(@new_agent.id)
    expect(response).to redirect_to "/"
  end

  it 'should not create user_session successfully' do
    allow(controller).to receive(:grant_day_pass_for_portal).and_return(false)
    allow(controller).to receive(:is_native_mobile?).and_return(true)
    post :create, params: { user_session: { email: @new_agent.email, password: "test1234" } }
    expect(session["user_credentials_id"]).to be_eql(@new_agent.id)
    expect(response).not_to be_nil
  end

  it 'should fail to create user_session since password is blank' do
    allow(controller).to receive(:grant_day_pass_for_portal).with(true).and_return(false)
    post :create, params: { user_session: { email: @new_agent.email } }
    expect(response).to redirect_to("/support/login")
  end

  it "should logout a user when sso is disabled" do
    log_in(@new_agent)
    post :destroy
    expect(session["user_credentials_id"]).to be_nil
    expect(response).to redirect_to "/"
  end

  it "should logout a user with nullify_current_login feature enabled" do
    log_in(@new_agent)
    allow_any_instance_of(Account).to receive(:nullify_current_login?).and_return(true)
    allow_any_instance_of(controller.class).to receive(:web_request?).and_return(true)
    post :destroy
    expect(session["user_credentials_id"]).to be_nil
    expect(response).to redirect_to "/"
  end

  context "Test post logout redirect uri" do
    it 'when cname is present' do
      log_in(@new_agent)
      portal = Portal.new({name: "#{Faker::Lorem.words(number: 1).join}", account_id: @account.id, portal_url: "#{Faker::Internet.domain_name}.com" })
      allow(@controller).to receive(:current_portal).and_return(portal)
      allow_any_instance_of(Account).to receive(:freshid_post_logout_redirect?).and_return(true)
      allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
      allow_any_instance_of(Account).to receive(:nullify_current_login?).and_return(true)
      allow_any_instance_of(controller.class).to receive(:web_request?).and_return(true)
      post :destroy, params: { view_portal_logout: portal.portal_url }
      expect(response.location).to match /^(?=.*[?&]hd=)(?=.*[?&]client_id=).*$/
    end

    it 'when cname is absent' do
      log_in(@new_agent)
      allow_any_instance_of(Account).to receive(:freshid_post_logout_redirect?).and_return(true)
      allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
      allow_any_instance_of(Account).to receive(:nullify_current_login?).and_return(true)
      allow_any_instance_of(controller.class).to receive(:web_request?).and_return(true)
      post :destroy, params: { view_portal_logout: 'portal_url' }
      expect(response.location).to match /^(?=.*[?&]client_id=).*$/
    end

    it 'when post logout redirect flag is disabled' do
      log_in(@new_agent)
      allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
      allow_any_instance_of(Account).to receive(:nullify_current_login?).and_return(true)
      allow_any_instance_of(controller.class).to receive(:web_request?).and_return(true)
      post :destroy, params: { view_portal_logout: 'portal_url' }
      expect(response.location).not_to match /^(?=.*[?&]client_id=).*$/
    end
  end

  it "should logout a user when sso is disabled", freshid: true do
    log_in(@new_agent)
    post :destroy
    expect(session["user_credentials_id"]).to be_nil
    expect(response.body).not_to be_nil
  end

  it "should logout freshid session", freshid: true do
    log_in(@new_agent)
    post :freshid_destroy, params: { redirect_uri: "/support/home"}
    expect(response).to redirect_to "/support/login"
  end

  it "should logout freshid V2 session", freshid: true do
    log_in(@new_agent)
    allow_any_instance_of(Account).to receive(:freshid_enabled?).and_return(false)
    allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
    post :freshid_destroy
    expect(response.body).to match("\/oauth\/authorize")
  end

  it "should logout and reset persistence token", freshid: true do
    agent = add_agent(@account, {role_ids: ["#{@account.roles.find_by(name: 'Account Admin')&.id}"]})
    agent.password = "test1234"
    agent.save!
    log_in(agent)
    allow_any_instance_of(Account).to receive(:freshid_enabled?).and_return(false)
    allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
    old_persistence_token = agent.persistence_token
    post :freshid_destroy
    expect(response.body).to match("\/oauth\/authorize")
    expect(agent.reload.persistence_token).not_to eql(old_persistence_token)
  end

  describe "#signup_complete" do
    context "when the token does not match any user" do
      it "redirects to login with a failure flash message" do
        post :signup_complete, params: { token: Authlogic::Random.friendly_token }
        expect(flash[:notice]).to match(I18n.t('signup_complete_failed'))
        expect(response).to redirect_to("/login")
      end
    end

    context "when the token matches a user" do
      let(:signup_user) { add_new_user(@account) }

      context "when the user is an active FreshID user and signup is not marked complete" do
        before do
          allow_any_instance_of(User).to receive(:active_freshid_user?).and_return(true)
        end

        it "delivers admin activation and redirects to support login for new account signup" do
          expect_any_instance_of(User).to receive(:deliver_admin_activation)
          post :signup_complete, params: { token: signup_user.perishable_token }
          expect(response).to redirect_to(%r{/support/login})
          expect(response.redirect_url).to include("new_account_signup=true")
        end
      end

      context "when the user is an active FreshID user and signup is already marked complete" do
        let(:aloha_complete_key) { Redis::RedisKeys::SIGNUP_VIA_ALOHA_COMPLETE % { account_id: @account.id } }

        before do
          allow_any_instance_of(User).to receive(:active_freshid_user?).and_return(true)
          BaseRedis.set_key_and_expiry(aloha_complete_key, '1', 2.hours.to_i)
        end

        after do
          BaseRedis.remove_key(aloha_complete_key)
        end

        it "does not deliver admin activation and redirects to getting started" do
          expect_any_instance_of(User).not_to receive(:deliver_admin_activation)
          post :signup_complete, params: { token: signup_user.perishable_token }
          expect(response).to redirect_to("/get-started")
        end
      end

      context "when the FreshID admin-activation branch does not apply" do
        before do
          allow_any_instance_of(User).to receive(:active_freshid_user?).and_return(false)
        end

        context "when the user session cannot be saved" do
          before do
            allow_any_instance_of(UserSession).to receive(:save).and_return(false)
          end

          it "sets flash and renders the login form" do
            post :signup_complete, params: { token: signup_user.perishable_token }
            expect(flash[:notice]).to match(I18n.t('signup_complete_failed'))
            expect(response).to render_template(:new)
          end
        end

        context "when the user session saves successfully" do
          context "with FreshID integration and user is not an active FreshID user" do
            before do
              allow_any_instance_of(Account).to receive(:freshid_integration_enabled?).and_return(true)
              allow_any_instance_of(User).to receive(:active_freshid_user?).and_return(false)
            end

            it "activates the user, unverifies primary email, and delivers account activation" do
              expect_any_instance_of(User).to receive(:deliver_account_activation)
              post :signup_complete, params: { token: signup_user.perishable_token }
              expect(response).to redirect_to("/get-started")
              expect(signup_user.reload.active).to eq(true)
              expect(signup_user.primary_email.reload.verified).to eq(false)
            end
          end

          context "when server-side session management (Heimdall) is enabled" do
            before do
              allow_any_instance_of(Account).to receive(:er_server_side_session_mgmt?).and_return(true)
            end

            it "sets the Heimdall cookie" do
              post :signup_complete, params: { token: signup_user.perishable_token }
              expect(response.cookies["heimdall"]).to be_present
            end
          end

          context "when the account has a Google domain" do
            before do
              @account.update!(google_domain: "example.com")
            end

            after do
              @account.update!(google_domain: nil)
            end

            it "redirects to the Google ITIL integration getting started path" do
              post :signup_complete, params: { token: signup_user.perishable_token }
              expect(response).to redirect_to("/itil/integration/google")
            end
          end

          it "redirects to the default getting started URL" do
            post :signup_complete, params: { token: signup_user.perishable_token }
            expect(response).to redirect_to("/get-started")
          end

          context "when Aloha signup complete is set in Redis" do
            let(:aloha_key) { Redis::RedisKeys::SIGNUP_VIA_ALOHA % { account_id: @account.id } }
            let(:aloha_complete_key) { Redis::RedisKeys::SIGNUP_VIA_ALOHA_COMPLETE % { account_id: @account.id } }
            let(:suppress_target_portal_key) do
              Redis::RedisKeys.key(:er_signup_complete_suppress_target_portal, @account.id)
            end

            before do
              BaseRedis.set_key_and_expiry(aloha_key, '1', 2.hours.to_i)
              BaseRedis.set_key_and_expiry(aloha_complete_key, '1', 2.hours.to_i)
            end

            after do
              BaseRedis.remove_key(aloha_key)
              BaseRedis.remove_key(aloha_complete_key)
              BaseRedis.remove_key(suppress_target_portal_key)
            end

            it "sets the ER signup complete suppress target portal Redis key and removes the Aloha complete flag" do
              expect(BaseRedis.key_exists?(aloha_key)).to eq(true)
              expect(BaseRedis.key_exists?(aloha_complete_key)).to eq(true)
              post :signup_complete, params: { token: signup_user.perishable_token }
              expect(response).to redirect_to("/get-started")
              # signup_via_aloha (account marker) is cleared by AlohaPostSignupFidSyncWorker after FID sync
              expect(BaseRedis.key_exists?(aloha_key)).to eq(true)
              expect(BaseRedis.key_exists?(aloha_complete_key)).to eq(false)
              expect(BaseRedis.key_exists?(suppress_target_portal_key)).to eq(true)
            end
          end
        end
      end
    end
  end

  it 'should send high intent for second user session' do
    allow(Rails.env).to receive(:production?).and_return(true)
    allow_any_instance_of(Subscription).to receive(:trial?).and_return(true)
    allow_any_instance_of(Account).to receive(:created_at).and_return(Time.current - 2.hours)
    key = Redis::RedisKeys::INTENT_SENT_TO_INTERSTELLAR % { account_id: @account.id }
    BaseRedis.remove_key(key)
    Sidekiq::Worker.clear_all
    Sidekiq::Testing.fake! do
      log_in(@new_agent)
      job = Sidekiq::Queues.jobs_by_queue['lightweight_low'].detect { |i| i['class'].eql?('Interstellar::SubscriptionEventsWorker') }
      expect(job).to be_present
      expect(BaseRedis.get_key(key)).to eq('true')
    end
  end

  it 'should not send high intent for second session when the flag is already set in redis' do
    allow(Rails.env).to receive(:production?).and_return(true)
    allow_any_instance_of(Subscription).to receive(:trial?).and_return(true)
    allow_any_instance_of(Account).to receive(:created_at).and_return(Time.current - 2.hours)
    key = Redis::RedisKeys::INTENT_SENT_TO_INTERSTELLAR % { account_id: @account.id }
    BaseRedis.set_key(key, true)
    Sidekiq::Worker.clear_all
    Sidekiq::Testing.fake! do
      log_in(@new_agent)
      job = Sidekiq::Queues.jobs_by_queue['lightweight_low'].detect { |i| i['class'].eql?('Interstellar::SubscriptionEventsWorker') }
      expect(job).not_to be_present
    end
  end

  it 'should send high intent for day 2 session' do
    allow(Rails.env).to receive(:production?).and_return(true)
    allow_any_instance_of(Subscription).to receive(:trial?).and_return(true)
    allow_any_instance_of(Account).to receive(:created_at).and_return(Time.current - 1.day)
    key = Redis::RedisKeys::INTENT_SENT_TO_INTERSTELLAR % { account_id: @account.id }
    BaseRedis.remove_key(key)
    Sidekiq::Worker.clear_all
    Sidekiq::Testing.fake! do
      log_in(@new_agent)
      job = Sidekiq::Queues.jobs_by_queue['lightweight_low'].detect { |i| i['class'].eql?('Interstellar::SubscriptionEventsWorker') }
      expect(job).to be_present
      expect(BaseRedis.get_key(key)).to eq('true')
    end
  end

  it 'should not send high intent for day 2 session when the flag is already set in redis' do
    allow(Rails.env).to receive(:production?).and_return(true)
    allow_any_instance_of(Subscription).to receive(:trial?).and_return(true)
    allow_any_instance_of(Account).to receive(:created_at).and_return(Time.current - 1.day)
    key = Redis::RedisKeys::INTENT_SENT_TO_INTERSTELLAR % { account_id: @account.id }
    BaseRedis.set_key(key, true)
    Sidekiq::Worker.clear_all
    Sidekiq::Testing.fake! do
      log_in(@new_agent)
      job = Sidekiq::Queues.jobs_by_queue['lightweight_low'].detect { |i| i['class'].eql?('Interstellar::SubscriptionEventsWorker') }
      expect(job).not_to be_present
    end
  end

  context "Logout redirect url validation cases" do
    it "should redirect to support url", freshid: true do
      log_in(@new_agent)
      post :freshid_destroy, params: { redirect_uri: "https://example.com"}
      expect(response).to redirect_to "/support/login"
    end
    it "check mobile for invalid redirect url", freshid: true do
      log_in(@new_agent)
      allow(@controller).to receive(:is_native_mobile?).and_return(true)
      post :freshid_destroy, params: { redirect_uri: "https://example.com"}
      expect(response).to redirect_to "/support/login"
    end
    it "check mobile for invalid redirect url with exception", freshid: true do
      log_in(@new_agent)
      allow(@controller).to receive(:is_native_mobile?).and_return(false)
      post :freshid_destroy, params: { redirect_uri: "http://example.com/invalid<char>"}
      expect(response).to redirect_to "/support/login"
    end
    it "check mobile for invalid redirect url with chinese chars", freshid: true do
      log_in(@new_agent)
      allow(@controller).to receive(:is_native_mobile?).and_return(true)
      post :freshid_destroy, params: { redirect_uri: "http://google.com/｡"}
      expect(response).to redirect_to "/support/login"
    end
    it "check mobile for valid redirect url", freshid: true do
      log_in(@new_agent)
      url = Freshid::V2::UrlGenerator.mobile_logout_url(Account.current.full_domain, { logout: 'success' })
      allow(@controller).to receive(:is_native_mobile?).and_return(true)
      post :freshid_destroy, params: { redirect_uri: url}
      expect(response).to redirect_to url
    end
    it "check web for account domain url", freshid: true do
      log_in(@new_agent)
      url = "https://#{Account.current.full_domain}/sso/dummy/login"
      post :freshid_destroy, params: { redirect_uri: url}
      expect(response).to redirect_to url
    end
    it "check web for account portal url", freshid: true do
      log_in(@new_agent)
      portal1 = Portal.new({name: "#{Faker::Lorem.words(number: 1).join}", account_id: @account.id, portal_url: "#{Faker::Internet.domain_name}.com" })
      portal1.save(validate: false)
      url = "https://#{portal1.portal_url}/sso/dummy/login"
      post :freshid_destroy, params: { redirect_uri: url}
      expect(response).to redirect_to url
    end
  end
end

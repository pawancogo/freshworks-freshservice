require 'spec_helper'

describe Support::LoginController do
  setup :activate_authlogic

  before_all do
    create_features
  end

  def create_features
    @account.features.send(:google_signin).create
    # @account.features.send(:facebook_signin).create
    # @account.features.send(:twitter_signin).create
    @account.features.send(:signup_link).create
  end

  it "should display portal login page" do
    main_portal = @account.main_portal_from_cache
    main_portal.sso_enabled = false
    main_portal.save(validate: false)
    get :new
    expect(response.body).to match("#{I18n.t('portal.login_portal')}")
    expect(response.body).to match("Google")
    #expect(response.body).to match("Facebook")
    expect(response.body).to match("Sign up")
    expect(response).to be_successful
  end

  it "should not display the restricted features in portal login page" do
    main_portal = @account.main_portal_from_cache
    main_portal.sso_enabled = false
    main_portal.save(validate: false)
    # @account.features.send(:facebook_signin).destroy
    @account.features.send(:signup_link).destroy
    get :new
    @account.reset_feature_from_cache_variable
    expect(@account.features_included?(:signup_link)).to be_falsey
    #expect(facebook_signin).to be_nil
    expect(response.body).to match("Google")
    #expect(response.body).to_not match("Facebook")
    expect(response.body).to_not match("Sign up")
    expect(response.body).to_not match("#{I18n.t('signup_help_information')}")
    #expect(response.body).to match("Twitter")
    expect(response).to be_successful
  end

  it "should display portal login page for sso_enabled account" do
    main_portal = @account.main_portal_from_cache
    main_portal.update_column(:sso_enabled, 1)
    main_portal.update_column(:sso_options, '{"sso_type":"2","login_url":"https://testsamlfd.onelogin.com","logout_url":"","cert_fingerprint":"40:1E:43:1E:8E:05:65:D0:AA:8F:C8:9A:94:9D:98:E3:A8:1C:AD:3C:52:BF:B3:61:29:B7:E2:AD:9A:28:3E:34"}')
    get :new
    expect(response.body).to match("https:\/\/testsamlfd.onelogin.com")
    main_portal.update_column(:sso_enabled, 0)
    main_portal.update_column(:sso_options, nil)
  end

  it "should allow user to login" do
    user = FactoryBot.build(:user, account: @account, email: Faker::Internet.email, user_role: SpecConstants::CUSTOM_ROLE)
    user.save!
    post :create, params: { :user_session=>{:email=> user.email, :password=>"test", :remember_me=>"0"} }
    #expect(response.body).to match("redirected")
    expect(response.body).to_not match("#{I18n.t('portal.login_portal')}")
    expect(response).to redirect_to "/"
  end

  it 'should allow user to login and not redirect' do
    user = FactoryBot.build(:user, account: @account, email: Faker::Internet.email, user_role: SpecConstants::CUSTOM_ROLE)
    user.save!
    allow_any_instance_of(AuthenticationSystem).to receive(:grant_day_pass_for_portal).and_return(false)
    post :create, params: { user_session: { email: user.email, password: 'test', remember_me: '0' } }
    # expect(response.body).to match("redirected")
    expect(response.body).to_not match("#{I18n.t('portal.login_portal')}")
    expect(response).not_to redirect_to('/')
  end

  # ONLY FOR COVERAGE
  context 'coverage check for captcha' do
    it 'check if the site key is sent', freshid: true do
      user = add_agent(@account, { role_ids: ["#{@account.roles.first.id}"] })
      allow_any_instance_of(Account).to receive(:recaptcha_secret_key).and_call_original
      post :create, params: { user_session: { email: user.email, password: 'test', remember_me: '0' }, 'g-recaptcha-response': true }
      expect(response).to_not be_successful
    end
    it 'check if the site key is sent', freshid: true do
      user = add_agent(@account, { role_ids: ["#{@account.roles.first.id}"] })
      allow_any_instance_of(Account).to receive(:recaptcha_secret_key).and_call_original
      post :create, params: { user_session: { email: user.email, password: 'test', remember_me: '0' }}
      expect(response).to_not be_successful
    end
  end

  it "should not allow user to login with an incorrect password or if the user is a deleted user" do
    customer = create_dummy_customer
    customer.deleted = true
    customer.save
    post :create, params: { :user_session=>{:email=>customer.email, :password=>"[FILTERED]", :remember_me=>"0"} }
    expect(response).to be_successful
    expect(response.body).to_not match("redirected")
    expect(response.body).to match("#{I18n.t('portal.login_portal')}")
    expect(response).to_not be_redirect 
  end

  it "recaptcha fail" do 
    user = add_new_user(@account)
    user.activate!({:user => {:password => "test",:password_confirmation => "test"}})
    allow_any_instance_of(User).to receive(:failed_login_count).and_return(6)
    post :create, params: { :user_session=>{:email=> user.email, :password=>"testy", :remember_me=>"0"} }
    allow_any_instance_of(Recaptcha::Configuration).to receive(:skip_verify_env).and_return([])
    post :create, params: { :user_session=>{:email=> user.email, :password=>"testy", :remember_me=>"0"}, :recaptcha_challenge_field => "xyds" }
    expect(response).to render_template "support/login/new"
  end

  describe 'When support_v2 feature is enabled' do
    describe '#new' do
      before(:each) do
        allow_any_instance_of(Account).to receive(:support_v2?).and_return(true)
      end
      it "renders support_v2 login page" do
        get :new
        expect(response).to render_template "layouts/_portal_v2_head"
        expect(response).to render_template "layouts/support_v2"
      end
    end
  end

  describe 'Default SSO Redirect and Auth Cases' do
    context 'Freshid V2 cases' do
      before_all do
        RSpec::Mocks.with_temporary_scope do
          @temp = @account
          Account.reset_current_account
          freshid_exception_message = ''
          begin
            @freshid_v2_account = Account.where('freshid_account_id is not null').first
            if @freshid_v2_account.nil?
              @freshid_v2_account = create_test_account('Freshid V2 Account', 'freshidv2-account-test', freshid_v2_account: true)
              @freshid_account_created = true
            end
            @account = @freshid_v2_account
            @freshid_v2_account.make_current
            allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
            @skip_freshid_test_cases = true if @freshid_v2_account.organisation.nil?
          rescue => e
            @skip_freshid_test_cases = true
            freshid_exception_message = e.message
          end
          skip("FreshID Server Down !! Skipping !! - Message - #{freshid_exception_message}") if @skip_freshid_test_cases
        end
      end

      it 'Test oauth authorize call for FreshID V1 account' do
        allow_any_instance_of(Account).to receive(:freshid_enabled?).and_return(true)
        allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(false)
        get :new
        expect(response.body).to match("\/oauth\/authorize")
      end

      it 'Test oauth authorize call for FreshID V2 account' do
        allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
        get :new
        expect(response.body).to match("\/oauth\/authorize")
      end

      it 'Test login call for FreshID V2 account' do
        allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
        allow_any_instance_of(Support::LoginController).to receive(:freshid_integration_enabled_and_not_logged_in?).and_return(false)
        get :new
        expect(response.body).to match("\/login")
      end

      it 'Test default sso redirect with redirect_default_sso feature enabled' do
        allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
        portal = @freshid_v2_account.main_portal
        portal_preferences = portal.preferences
        payload = {}
        payload['id'] = Faker::Number.number(digits: 10).to_i
        payload['uri'] = "https://#{Account.current.organisation_domain}/sp/SAML/356058714028148175/login"
        payload['display_name'] = 'Azure AD Before'
        portal_preferences['sso_redirect'] = payload
        portal.update_column(:preferences, portal_preferences)
        allow_any_instance_of(Support::LoginController).to receive(:freshid_integration_enabled_and_not_logged_in?).and_return(false)
        get :new
        expect(response.body).to match("\/SAML")
        expect(response.body).to match("356058714028148175")
      end
    end
  end
end

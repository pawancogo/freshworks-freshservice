# frozen_string_literal: true
require 'spec_helper'

RSpec.describe FreshidController do
  include GroupHelper

  setup :activate_authlogic

  before_all do
    User.reset_current
    @user = add_new_user(@account)
    @round_robin_group = create_group(@account, { name: 'Round Robin group' })
    @new_agent = add_agent(@account, { role_ids: [@account.roles.find_by(name: 'Account Admin')&.id], group_id: @round_robin_group.id })
    @new_agent.password = 'test1234'
    @new_agent.save!
    @new_agent.reload
    @agent2 = add_agent(@account, { role_ids: [@account.roles.find_by(name: 'Account Admin')&.id], group_id: @round_robin_group.id })
    @agent2.password = 'test1234'
    @agent2.save!
    @agent2.reload
  end

  context 'with nullify_current_login enabled' do

    it 'should place current user at the beginning of round_robin_queue on freshid login' do
      @account.enable_nullify_current_login!
      allow(controller).to receive(:fetch_user_by_code).and_return(@agent2)
      allow(controller).to receive(:first_consecutive_web_login?).and_return(true)
      @round_robin_group.update(ticket_assign_type: 1)
      Sidekiq::Testing.inline! do
        get :authorize_callback
      end
      list = @round_robin_group.round_robin_queue
      expect(list.first.to_i).to eq(@agent2.id)
    end

    it 'should not change current_user position in round_robin_queue on freshid login when non first_consecutive_web_login' do
      @account.enable_nullify_current_login!
      allow(controller).to receive(:fetch_user_by_code).and_return(@new_agent)
      allow(controller).to receive(:first_consecutive_web_login?).and_return(false)
      @round_robin_group.update(ticket_assign_type: 1)
      Sidekiq::Testing.inline! do
        get :authorize_callback
      end
      list = @round_robin_group.round_robin_queue
      refute_equal(list.first.to_i, @new_agent.id)
      @account.clear_nullify_current_login!
    end
  end

  context 'Freshid V2 SSO Migration', :sidekiq_testing_disable do
    it 'should enqueue sso migration for v2' do
      @account.add_freshid_v2_sso_migration_details(:test_completed, true)
      queue = Sidekiq::Queue.new('heavyjob_migration')
      initial_size = queue.size
      post :migrate_sso_account, format: :json
      expect(initial_size + 1).to eql(queue.size)
    end

    it 'should not enqueue sso migration for v2' do
      BaseRedis.remove_key(Redis::RedisKeys.key(:freshid_v2_sso_migration, @account.id))
      queue = Sidekiq::Queue.new('heavyjob_migration')
      initial_size = queue.size
      post :migrate_sso_account, format: :json
      expect(initial_size).to eql(queue.size)
    end
  end

  it 'should return occasional and daypassconsumed in response for mobile use case' do
    @account.enable_nullify_current_login!
    allow_any_instance_of(User).to receive(:day_pass_granted_on).and_return(false)
    allow_any_instance_of(User).to receive(:occasional_agent?).and_return(false)
    query_params = { login: 'success', token: @agent2.mobile_auth_token, email: @agent2.email,
                     is_agent: true, requester_name: @agent2.name, account_id: Account.current.id,
                     user_id: @agent2.id, isOccasionalAgent: false, isDaypassConsumed:false }
    allow(controller).to receive(:fetch_user_by_code).and_return(@agent2)
    allow(controller).to receive(:first_consecutive_web_login?).and_return(true)
    Sidekiq::Testing.inline! do
      get :authorize_callback, params: {fl: 2}
    end
    expect(response.body.include?('isDaypassConsumed=false')).to eq(true)
    expect(response.body.include?('isOccasionalAgent=false')).to eq(true)
    expect(response).to redirect_to Freshid::V2::UrlGenerator.mobile_login_url(Account.current.full_domain, query_params)
  end

  it 'should return occasional true and daypassconsumed true in response for mobile use case' do
    @account.enable_nullify_current_login!
    allow_any_instance_of(User).to receive(:day_pass_granted_on).and_return(true)
    allow_any_instance_of(User).to receive(:occasional_agent?).and_return(true)
    query_params = { login: 'success', token: @agent2.mobile_auth_token, email: @agent2.email,
                     is_agent: true, requester_name: @agent2.name, account_id: Account.current.id,
                     user_id: @agent2.id, isOccasionalAgent: true, isDaypassConsumed:true }
    allow(controller).to receive(:fetch_user_by_code).and_return(@agent2)
    allow(controller).to receive(:first_consecutive_web_login?).and_return(true)
    Sidekiq::Testing.inline! do
      get :authorize_callback, params: {fl: 2}
    end
    expect(response.body.include?('isDaypassConsumed=true')).to eq(true)
    expect(response.body.include?('isOccasionalAgent=true')).to eq(true)
    expect(response).to redirect_to Freshid::V2::UrlGenerator.mobile_login_url(Account.current.full_domain, query_params)
  end

  it 'should return occasional false and daypassconsumed true in response for mobile use case' do
    @account.enable_nullify_current_login!
    allow_any_instance_of(User).to receive(:day_pass_granted_on).and_return(true)
    allow_any_instance_of(User).to receive(:occasional_agent?).and_return(false)
    query_params = { login: 'success', token: @agent2.mobile_auth_token, email: @agent2.email,
                     is_agent: true, requester_name: @agent2.name, account_id: Account.current.id,
                     user_id: @agent2.id, isOccasionalAgent: false, isDaypassConsumed:true }
    allow(controller).to receive(:fetch_user_by_code).and_return(@agent2)
    allow(controller).to receive(:first_consecutive_web_login?).and_return(true)
    Sidekiq::Testing.inline! do
      get :authorize_callback, params: {fl: 2}
    end
    expect(response.body.include?('isDaypassConsumed=true')).to eq(true)
    expect(response.body.include?('isOccasionalAgent=false')).to eq(true)
    expect(response).to redirect_to Freshid::V2::UrlGenerator.mobile_login_url(Account.current.full_domain, query_params)
  end

  it 'should return occasional true and daypassconsumed false in response for mobile use case' do
    @account.enable_nullify_current_login!
    allow_any_instance_of(User).to receive(:day_pass_granted_on).and_return(false)
    allow_any_instance_of(User).to receive(:occasional_agent?).and_return(true)
    query_params = { login: 'success', token: @agent2.mobile_auth_token, email: @agent2.email,
                     is_agent: true, requester_name: @agent2.name, account_id: Account.current.id,
                     user_id: @agent2.id, isOccasionalAgent: true, isDaypassConsumed:false }
    allow(controller).to receive(:fetch_user_by_code).and_return(@agent2)
    allow(controller).to receive(:first_consecutive_web_login?).and_return(true)
    Sidekiq::Testing.inline! do
      get :authorize_callback, params: {fl: 2}
    end
    expect(response.body.include?('isDaypassConsumed=false')).to eq(true)
    expect(response.body.include?('isOccasionalAgent=true')).to eq(true)
    expect(response).to redirect_to Freshid::V2::UrlGenerator.mobile_login_url(Account.current.full_domain, query_params)
  end

  it 'test mobile pkce failure with invalid_parameters' do
    params_hash = { sample: '123' }
    allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
    allow(AuthHelper).to receive(:validate_mobile_access_token).and_return(true)
    post :mobile_auth_token, controller_params(params_hash)
    parsed_response = parse_response response.body
    assert_response 400
    assert_equal parsed_response['login'], 'failed'
    assert_equal parsed_response['message'], 'Invalid parameters'
  end

  it 'test mobile pkce success' do
    org_domain = Faker::Internet.domain_name
    allow_any_instance_of(Account).to receive(:organisation_domain).and_return(org_domain)
    allow_any_instance_of(Account).to receive(:users).and_return(@user)
    allow_any_instance_of(User).to receive(:find_by_freshid_uuid).and_return(@user)
    allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
    allow_any_instance_of(User).to receive(:where).and_return(@user)
    allow_any_instance_of(User).to receive(:save).and_return(true)
    allow_any_instance_of(User).to receive(:record).and_return(@user)
    allow(AuthHelper).to receive(:validate_mobile_access_token).and_return(true)
    @controller.request.env['HTTP_USER_AGENT'] = { /#{AppConfig['app_name']}_Native/ => 'h' }
    params_hash = { id: '12345', access_token: 'abcd', expires_in: 1000 }
    post :mobile_auth_token, controller_params(params_hash)
    parsed_response = parse_response response.body
    assert_response 200
    assert_equal parsed_response['login'], 'success'
    assert_equal parsed_response['token'], @user.mobile_auth_token
    assert_equal parsed_response['email'], @user.email
  end

  it 'test mobile pkce with invalid access token' do
    org_domain = Faker::Internet.domain_name
    allow_any_instance_of(Account).to receive(:organisation_domain).and_return(org_domain)
    allow_any_instance_of(Account).to receive(:users).and_return(@user)
    allow_any_instance_of(User).to receive(:find_by_freshid_uuid).and_return(@user)
    allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
    allow_any_instance_of(User).to receive(:where).and_return(@user)
    allow_any_instance_of(User).to receive(:save).and_return(true)
    allow_any_instance_of(User).to receive(:record).and_return(@user)
    allow(AuthHelper).to receive(:validate_mobile_access_token).and_return(false)
    @controller.request.env['HTTP_USER_AGENT'] = { /#{AppConfig['app_name']}_Native/ => 'h' }
    params_hash = { id: '12345', access_token: 'abcd', expires_in: 1000 }
    post :mobile_auth_token, params: params_hash
    parsed_response = parse_response response.body
    assert_response 400
    assert_equal parsed_response['login'], 'failed'
    assert_equal parsed_response['message'], 'Invalid access token in request'
  end

  context 'Test post logout redirect uri' do
    it 'when cname is present' do
      portal = Portal.new({name: "#{Faker::Lorem.words(number: 1).join}", account_id: @account.id, portal_url: "#{Faker::Internet.domain_name}.com" })
      allow(controller).to receive(:current_portal).and_return(portal)
      allow_any_instance_of(Account).to receive(:freshid_post_logout_redirect?).and_return(true)
      allow_any_instance_of(Account).to receive(:freshid_v2_sso_migration?).and_return(true)
      allow(controller).to receive(:logged_in_via_sso?).and_return(false)
      allow(controller).to receive(:edit_itil_multiple_portal_url).and_return('fs.com/support/home')
      allow(controller).to receive(:fetch_user_by_code_sso_migration).and_return({access_token: 'dummy'})
      Sidekiq::Testing.inline! do
        get :authorize_callback, params: { testing_sso: 'dummy_value' }
      end
      expect(response.location).to match /^(?=.*[?&]hd=)(?=.*[?&]client_id=).*$/
    end

    it 'when cname is absent' do
      allow_any_instance_of(Account).to receive(:freshid_post_logout_redirect?).and_return(true)
      allow_any_instance_of(Account).to receive(:freshid_v2_sso_migration?).and_return(true)
      allow(controller).to receive(:logged_in_via_sso?).and_return(false)
      allow(controller).to receive(:edit_itil_multiple_portal_url).and_return('fs.com/support/home')
      allow(controller).to receive(:fetch_user_by_code_sso_migration).and_return({access_token: 'dummy'})
      Sidekiq::Testing.inline! do
        get :authorize_callback, params: { testing_sso: 'dummy_value' }
      end
      expect(response.location).to match /^(?=.*[?&]client_id=).*$/
    end

    it 'when post logout redirect flag is disabled' do
      allow_any_instance_of(Account).to receive(:freshid_v2_sso_migration?).and_return(true)
      allow(controller).to receive(:logged_in_via_sso?).and_return(true)
      allow(controller).to receive(:fetch_user_by_code_sso_migration).and_return({access_token: 'dummy'})
      Sidekiq::Testing.inline! do
        get :authorize_callback, params: { testing_sso: 'dummy_value' }
      end
      expect(response.location).not_to match /^(?=.*[?&]client_id=).*$/
    end
  end

  context 'negative cases' do
    it 'should not able to access the page if user is nil' do
      allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(false)
      allow(controller).to receive(:auth_flag_set?).and_return(false)
      allow(controller).to receive(:fetch_user_by_code).and_return(@agent2)
      allow_any_instance_of(User).to receive(:nil?).and_return(true)
      Sidekiq::Testing.inline! do
        get :authorize_callback, params: {fl: 2}
      end
      expect(response).to redirect_to support_home_path(params: { login_error: true })
      expect(session[:flash_message]).to(eq(I18n.t('flash.general.access_denied')))
    end

    it 'should not able to access the page if user is nil and freshid org v2 enabled' do
      allow(controller).to receive(:fetch_user_by_code).and_return(@agent2)
      allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
      allow_any_instance_of(User).to receive(:nil?).and_return(true)
      Sidekiq::Testing.inline! do
        get :authorize_callback, params: {fl: 1}
      end
      expect(response).to redirect_to support_login_path(params: {fl: 1})
    end
  end

  context 'MSP Logout Scenario' do
    before do
      allow(Freshid::V2::UrlGenerator).to receive(:freshid_logout).and_return('http://example.com/logout')
    end

    it 'should not redirect to logout for msp invalidated session' do
      allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
      allow(Freshid::V2::LoginUtil).to receive(:fetch_user_by_code).and_return({ user: @agent2, access_token: 'dummy_token' })
      allow(@agent2).to receive(:allow_to_login?).and_return(true)
      Sidekiq::Testing.inline! do
        get :authorize_callback, params: {fl: 2}
      end
      expect(response).not_to redirect_to('http://example.com/logout')
    end

    it 'should redirect to logout for msp invalidated session' do
      allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
      allow(Freshid::V2::LoginUtil).to receive(:fetch_user_by_code).and_return({ user: @agent2, access_token: 'dummy_token' })
      allow(@agent2).to receive(:allow_to_login?).and_return(false)
      Sidekiq::Testing.inline! do
        get :authorize_callback, params: {fl: 2}
      end
      expect(response).to redirect_to('http://example.com/logout')
    end
  end

  context 'Spam watcher Temporary & Permanent blocking' do
    before(:each) do
      @account.enable_nullify_current_login!
      allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(false)
      allow(controller).to receive(:auth_flag_set?).and_return(false)
      allow(controller).to receive(:first_consecutive_web_login?).and_return(true)
    end

    it 'should throw temporary flash message for temporary blocking' do
      @agent2.blocked = true
      @agent2.blocked_at = '2400-01-01 00:00:00 UTC'
      @agent2.save!
      @agent2.reload
      allow(controller).to receive(:fetch_user_by_code).and_return(@agent2)
      Sidekiq::Testing.inline! do
        get :authorize_callback, params: {fl: 2}
      end
      expect(response).to redirect_to support_home_path(params: { login_error: true })
      expect(flash[:error]).to(eq(I18n.t('activerecord.errors.messages.temporary_login_error')))
    end

    it 'should login successfully' do
      @agent2.blocked = false
      @agent2.blocked_at = nil
      @agent2.save!
      @agent2.reload
      allow(controller).to receive(:fetch_user_by_code).and_return(@agent2)
      Sidekiq::Testing.inline! do
        get :authorize_callback, params: {fl: 2}
      end
      expect(response).not_to redirect_to support_home_path(params: { login_error: true })
    end

    it 'failed login' do
      @agent2.blocked = false
      @agent2.blocked_at = nil
      @agent2.save!
      @agent2.reload
      allow(controller).to receive(:fetch_user_by_code).and_return(@agent2)
      allow_any_instance_of(AuthenticationSystem).to receive(:grant_day_pass_for_portal).and_return(false)
      Sidekiq::Testing.inline! do
        get :authorize_callback, params: {fl: 2}
      end
      expect(response).not_to redirect_to('/')
    end

    it 'should throw permanent flash message for permanent blocking' do
      @agent2.blocked = true
      @agent2.blocked_at = '2200-01-01 00:00:00 UTC'
      @agent2.save!
      @agent2.reload
      allow(controller).to receive(:fetch_user_by_code).and_return(@agent2)
      Sidekiq::Testing.inline! do
        get :authorize_callback, params: {fl: 2}
      end
      expect(response).to redirect_to support_home_path(params: { login_error: true })
      expect(flash[:error]).to(eq(I18n.t('activerecord.errors.messages.permanent_login_error')))
    end
  end

  context 'Freshworks support agent access' do
    it 'freshworks support agent not google login, active false' do
      allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
      allow_any_instance_of(Account).to receive(:er_fw_support_mode?).and_return(true)
      allow(controller).to receive(:freshid_google_login?).and_return(false)
      temp_agent = add_agent(@account, { role_ids: [@account.roles.find_by(name: 'Account Admin')&.id] })
      temp_agent.blocked = false
      temp_agent.blocked_at = nil
      temp_agent.agent.agent_type = 2
      temp_agent.save!
      temp_agent.reload
      allow(Freshid::V2::LoginUtil).to receive(:fetch_user_by_code).and_return({ user: temp_agent, access_token: 'dummy_token' })
      Sidekiq::Testing.inline! do
        get :authorize_callback, params: {fl: 2}
      end
      expect(response).not_to redirect_to support_home_path(params: { login_error: true })
    end

    it 'freshworks support agent not google login, active true' do
      allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
      allow_any_instance_of(Account).to receive(:er_fw_support_mode?).and_return(true)
      allow(controller).to receive(:freshid_google_login?).and_return(false)
      allow_any_instance_of(FreshidController).to receive(:active_freshworks_support_and_agent_access?).and_return(true)
      temp_agent = add_agent(@account, { role_ids: [@account.roles.find_by(name: 'Account Admin')&.id] })
      temp_agent.blocked = false
      temp_agent.blocked_at = nil
      temp_agent.agent.agent_type = 2
      temp_agent.save!
      temp_agent.reload
      allow(Freshid::V2::LoginUtil).to receive(:fetch_user_by_code).and_return({ user: temp_agent, access_token: 'dummy_token' })
      Sidekiq::Testing.inline! do
        get :authorize_callback, params: {fl: 2}
      end
      expect(response).not_to redirect_to support_home_path(params: { login_error: true })
    end

    it 'freshworks support agent not google login, default agent' do
      allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
      allow_any_instance_of(Account).to receive(:er_fw_support_mode?).and_return(true)
      allow(controller).to receive(:freshid_google_login?).and_return(false)
      temp_agent = add_agent(@account, { role_ids: [@account.roles.find_by(name: 'Account Admin')&.id] })
      temp_agent.blocked = false
      temp_agent.blocked_at = nil
      temp_agent.agent.agent_type = 1
      temp_agent.save!
      temp_agent.reload
      allow(Freshid::V2::LoginUtil).to receive(:fetch_user_by_code).and_return({ user: temp_agent, access_token: 'dummy_token' })
      Sidekiq::Testing.inline! do
        get :authorize_callback, params: {fl: 2}
      end
      expect(response).not_to redirect_to support_home_path(params: { login_error: true })
    end

    it 'freshworks support agent google login, fw agent' do
      allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
      allow_any_instance_of(Account).to receive(:er_fw_support_mode?).and_return(true)
      allow(controller).to receive(:freshid_google_login?).and_return(true)
      temp_agent = add_agent(@account, { role_ids: [@account.roles.find_by(name: 'Account Admin')&.id] })
      temp_agent.blocked = false
      temp_agent.blocked_at = nil
      temp_agent.agent.agent_type = 1
      temp_agent.save!
      temp_agent.reload
      allow(Freshid::V2::LoginUtil).to receive(:fetch_user_by_code).and_return({ user: temp_agent, access_token: 'dummy_token' })
      Sidekiq::Testing.inline! do
        get :authorize_callback, params: {fl: 2}
      end
      expect(response).not_to redirect_to support_home_path(params: { login_error: true })
    end

    it 'freshworks support agent google login, fw agent' do
      allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
      allow_any_instance_of(Account).to receive(:er_fw_support_mode?).and_return(true)
      allow(controller).to receive(:freshid_google_login?).and_return(true)
      temp_agent = add_agent(@account, { role_ids: [@account.roles.find_by(name: 'Account Admin')&.id] })
      temp_agent.blocked = false
      temp_agent.blocked_at = nil
      temp_agent.agent.agent_type = 1
      temp_agent.save!
      temp_agent.reload
      allow(Freshid::V2::LoginUtil).to receive(:fetch_user_by_code).and_return({ user: nil, access_token: 'dummy_token' })
      Sidekiq::Testing.inline! do
        get :authorize_callback, params: {fl: 2}
      end
      expect(response).not_to redirect_to support_home_path(params: { login_error: true })
    end

    it 'validates freshid_google_login? method' do
      response_token = JWT.encode({ auth_entry_ids: [{ auth_id: FRESH_ID_V2_CONFIG[:freshid_google_auth_id].to_s }] }, nil, 'none')
      expect(controller.send(:freshid_google_login?, response_token)).to be true

      invalid_response_token = JWT.encode({ auth_entry_ids: [{ auth_id: 'invalid_auth_id' }] }, nil, 'none')
      expect(controller.send(:freshid_google_login?, invalid_response_token)).to be false
    end

    it 'returns true if freshworks support is active' do
      allow_any_instance_of(Account).to receive_message_chain(:freshworks_support, :active?).and_return(true)
      expect(controller.send(:active_freshworks_support_and_agent_access?)).to be true
    end

    it 'returns false if freshworks support is not active' do
      allow_any_instance_of(Account).to receive_message_chain(:freshworks_support, :active?).and_return(false)
      expect(controller.send(:active_freshworks_support_and_agent_access?)).to be false
    end
  end

  context 'remove_suppress_target_portal_flag' do
    before do
      @er_signup_suppress_key = Redis::RedisKeys.key(:er_signup_complete_suppress_target_portal, @account.id)
      allow(controller).to receive(:current_account).and_return(@account)
      allow(BaseRedis).to receive(:key_exists?).with(@er_signup_suppress_key).and_return(true)
      allow(BaseRedis).to receive(:remove_key).with(@er_signup_suppress_key)
    end

    it 'removes the er_signup_complete_suppress_target_portal redis key when it exists' do
      controller.send(:remove_suppress_target_portal_flag)
      expect(BaseRedis).to have_received(:remove_key).with(@er_signup_suppress_key)
    end
  end

  describe '#handle_server_side_session_management' do
    let(:user) { @new_agent }

    before do
      allow(controller).to receive(:set_heimdall_cookie)
      allow(controller).to receive(:set_portal_authorization_cookie)
      allow(controller).to receive(:handle_login_failure)
    end

    it 'calls set_portal_authorization_cookie' do
      controller.send(:handle_server_side_session_management, user)
      expect(controller).to have_received(:set_portal_authorization_cookie)
    end

    context 'when set_heimdall_cookie raises an error' do
      before do
        allow(controller).to receive(:set_heimdall_cookie).and_raise(StandardError, 'heimdall error')
      end

      it 'calls handle_login_failure and skips set_portal_authorization_cookie' do
        controller.send(:handle_server_side_session_management, user)
        expect(controller).to have_received(:handle_login_failure)
        expect(controller).not_to have_received(:set_portal_authorization_cookie)
      end
    end
  end
end

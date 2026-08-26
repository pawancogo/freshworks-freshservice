# frozen_string_literal: true

require 'spec_helper'
RSpec.describe AuthHelper, type: :unit do
  include RolesHelper
  include JwtTestHelper
  self.use_transactional_tests = true
  before { @account = create_test_account }
  it 'construct fsoncall privilege for sd agent' do
    primary_workspace = Workspace.primary_workspace
    test_role = @account.roles.agent_role
    ws_info = {
      role: test_role.id,
      workspace_info: [
        { workspace_id: primary_workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, role_type: 2  }] }
      ]
    }
    agent = add_test_esm_agent(@account, ws_info)
    user_permission = Ocs::Authenticator.new(nil).safe_send('construct_fsoncall_privilege', agent)
    expect(user_permission[0][:privileges]).to(eq('1'))
  end
  it 'construct fsoncall privilege for agent with view schedules' do
    primary_workspace = Workspace.primary_workspace
    test_role = create_role(name: "role_#{SecureRandom.hex(6)}", privilege_list: %w[view_schedules])
    ws_info = {
      role: test_role.id,
      workspace_info: [
        { workspace_id: primary_workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, role_type: 2  }] }
      ]
    }
    agent = add_test_esm_agent(@account, ws_info)
    user_permission = Ocs::Authenticator.new(nil).safe_send('construct_fsoncall_privilege', agent)
    expect(user_permission[0][:privileges]).to(eq('3'))
  end
  it 'construct fsoncall privilege for agent with manage schedules' do
    primary_workspace = Workspace.primary_workspace
    test_role = create_role(name: "role_#{SecureRandom.hex(6)}", privilege_list: %w[view_schedules manage_schedules])
    ws_info = {
      role: test_role.id,
      workspace_info: [
        { workspace_id: primary_workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, role_type: 2  }] }
      ]
    }
    agent = add_test_esm_agent(@account, ws_info)
    user_permission = Ocs::Authenticator.new(nil).safe_send('construct_fsoncall_privilege', agent)
    expect(user_permission[0][:privileges]).to(eq('7'))
  end

  context '#issuer' do
    it 'when valid jwt is passed with dummytoken' do
      auth = 'dummytoken'
      result = AuthHelper.issuer(auth)
      expect(result).to be_nil
    end

    it 'when valid jwt is passed with invalid_auth' do
      auth = 'invalid_auth'
      result = AuthHelper.issuer(auth)
      expect(result).to be_nil
    end
  end

  context 'api key case insensitivity cases' do
    it 'should get user based on api key' do
      user = add_test_agent(@account)
      username = 'Test1234Test1234'
      user.single_access_token = username
      user.save!
      user_from_token = AuthHelper.send('get_token_user', username)
      expect(user_from_token.email).to(eq(user.email))
    end

    it 'should return empty based on api key' do
      user = add_test_agent(@account)
      username = 'Test1234Test1234'
      user.single_access_token = username
      user.save!
      user_from_token = AuthHelper.send('get_token_user', username.downcase)
      expect(user_from_token).to be_nil
    end
  end

  context 'mobile_access_token cases' do
    before do
      allow(self).to receive(:retrieve_fid_oauth_secret_from_cache).and_return({ 'kid' => '558597266701175193' })
    end

    it 'mobile_access_token - nil token' do
      resp = AuthHelper.send('validate_mobile_access_token', nil, '12331')
      expect(resp).to be_falsey
    end
    it 'mobile_access_token - invalid token' do
      resp = AuthHelper.send('validate_mobile_access_token', Random.hex, '12331')
      expect(resp).to be_falsey
    end
    it 'mobile_access_token - valid token' do
      organisation = Organisation.create(name: Faker::Lorem.word, org_uid: Faker::Lorem.characters(number: 15), domain: 'satheesh1.staging.myfreshworks.dev')
      OrgAccount.create(account_id: @account.id, org_id: organisation.id)
      token = generate_fid_oauth_jwt
      jwt_valid = [{
                     'jti': 324324902935454,
                     'user_email': 'sample@freshservice.com',
                     'organisation_id': @account.organisation.org_uid,
                     'account_id':122,
                     'bundle_id': 4567,
                     'organisation_domain': 'xyz.myfreshorks.com',
                     'app_id': 1271198,
                     'iat': 1671429133,
                     'exp': 1671429133,
                     'sub': 1
                   }.transform_keys(&:to_s)]
      allow(JWT).to receive(:decode).and_return(jwt_valid)
      resp = AuthHelper.send('validate_mobile_access_token', token, 1)
      expect(resp).to be_truthy
    end
    it 'mobile_access_token - valid token of different user' do
      organisation = Organisation.create(name: Faker::Lorem.word, org_uid: Faker::Lorem.characters(number: 15), domain: 'satheesh1.staging.myfreshworks.dev')
      OrgAccount.create(account_id: @account.id, org_id: organisation.id)
      token = generate_fid_oauth_jwt
      jwt_valid = [{
                     'jti': 324324902935454,
                     'user_email': 'sample@freshservice.com',
                     'organisation_id': @account.organisation.org_uid,
                     'account_id':122,
                     'bundle_id': 4567,
                     'organisation_domain': 'xyz.myfreshorks.com',
                     'app_id': 1271198,
                     'iat': 1671429133,
                     'exp': 1671429133,
                     'sub': 1
                   }.transform_keys(&:to_s)]
      allow(JWT).to receive(:decode).and_return(jwt_valid)
      resp = AuthHelper.send('validate_mobile_access_token', token, 12314)
      expect(resp).to be_falsey
    end
    it 'mobile_access_token - could not decrypt token' do
      organisation = Organisation.create(name: Faker::Lorem.word, org_uid: Faker::Lorem.characters(number: 15), domain: 'satheesh1.staging.myfreshworks.dev')
      OrgAccount.create(account_id: @account.id, org_id: organisation.id)
      token = generate_fid_oauth_jwt
      jwt_valid = nil
      allow(JWT).to receive(:decode).and_return(jwt_valid)
      resp = AuthHelper.send('validate_mobile_access_token', token, 12314)
      expect(resp).to be_falsey
    end
  end

  context 'fid oauth cases' do
    before do
      allow(self).to receive(:retrieve_fid_oauth_secret_from_cache).and_return({ 'kid' => '558597266701175193' })
      allow(self).to receive(:retrieve_fid_secret_from_cache).and_return({ 'kid' => '92595710205972640' })
    end

    it 'validate_fid_oauth_token - oauth case' do
      organisation = Organisation.create(name: Faker::Lorem.word, org_uid: Faker::Lorem.characters(number: 15), domain: 'satheesh1.staging.myfreshworks.dev')
      OrgAccount.create(account_id: @account.id, org_id: organisation.id)
      token = generate_fid_oauth_jwt
      hash = AuthHelper.send('get_decoded_jwt_token', token)
      jwt_valid = [{
                     'jti': 324324902935454,
                     'user_email': 'sample@freshservice.com',
                     'organisation_id': @account.organisation.org_uid,
                     'account_id':122,
                     'bundle_id': 4567,
                     'organisation_domain': 'xyz.myfreshorks.com',
                     'scope': %w[x.tickets.dummy freshdesk.tickets.write freshchat.converstation.read],
                     'app_id': 1271198,
                     'iat': 1671429133,
                     'exp': 1671429133,
                     'sub': 1
                   }.transform_keys(&:to_s)]
      allow(JWT).to receive(:decode).and_return(jwt_valid)
      resp = AuthHelper.send('validate_fid_oauth_token', token, hash)
      expect(resp).to eq(jwt_valid)
    end
    it 'validate_fid_oauth_token without kid - oauth case' do
      organisation = Organisation.create(name: Faker::Lorem.word, org_uid: Faker::Lorem.characters(number: 15), domain: 'satheesh1.staging.myfreshworks.dev')
      OrgAccount.create(account_id: @account.id, org_id: organisation.id)
      token = generate_fid_oauth_jwt
      hash = AuthHelper.send('get_decoded_jwt_token', token)
      hash.delete('kid')
      allow(JWT).to receive(:decode).and_return(nil)
      resp = AuthHelper.send('validate_fid_oauth_token', token, hash)
      expect(resp).to be_nil
    end
    it 'validate_fid_oauth_token without org - oauth case' do
      allow(self).to receive(:retrieve_fid_oauth_secret_from_cache).and_raise(
        StandardError,
        'FID Oauth Exception while calling the FreshId API to retrieve the pub cert, msg: no org'
      )
      expect { generate_fid_oauth_jwt }.to raise_error(StandardError)
    end
    it 'freshid_oauth_token - false case' do
      resp = AuthHelper.send('freshid_oauth_token?', nil)
      expect(resp).to be_nil
    end
    it 'freshid_oauth_token - true case' do
      resp = AuthHelper.send('freshid_oauth_token?', 'Bearer fwoauth_tokenval')
      expect(resp).to be_truthy
    end
    it 'valid_organisation - false case' do
      resp = AuthHelper.send('valid_organisation?', 'xyz.com')
      expect(resp).to be_falsey
    end
    it 'validate_fid_oauth_token - non auth case' do
      @agent = add_test_agent(@account)
      organisation = Organisation.create(name: Faker::Lorem.word, org_uid: Faker::Lorem.characters(number: 15), domain: 'satheesh1.staging.myfreshworks.dev')
      OrgAccount.create(account_id: @account.id, org_id: organisation.id)
      token = generate_fid_jwt
      AuthHelper.send('get_decoded_jwt_token', token)
      jwt_valid = [{
                     'jti': 324324902935454,
                     'user_email': 'sample@freshservice.com',
                     'organisation_id': @account.organisation.org_uid,
                     'account_id':122,
                     'bundle_id': 4567,
                     'organisation_domain': 'xyz.myfreshorks.com',
                     'scope': %w[x.tickets.dummy freshdesk.tickets.write freshchat.converstation.read],
                     'app_id': 1271198,
                     'iat': 1671429133,
                     'exp': 1671429133,
                     'sub': 1
                   }.transform_keys(&:to_s)]
      # Stub AuthHelper path: allow(self) in before does not apply inside validate_fid_token.
      allow(AuthHelper).to receive(:retrieve_fid_secret_from_cache).and_return({ 'n' => 'test_n', 'e' => 'test_e' })
      allow(AuthHelper).to receive(:get_pub_key).and_return(double('public_key'))
      allow(JWT).to receive(:decode).and_return(jwt_valid)
      resp = AuthHelper.send('validate_fid_token', token)
      expect(resp).to eq(jwt_valid)
    end
  end

  context '#get_user_by_username' do
    before do
      @agent = add_test_agent(@account)
    end

    it 'returns user when allow_inactive_user is true and user is inactive but alive' do
      @agent.active = false
      @agent.save
      user = AuthHelper.send('get_user_by_username', @agent.id, true)
      expect(user).to eq(@agent)
    end

    it 'returns user when allow_inactive_user is true and user is active and alive' do
      @agent.active = true
      @agent.save
      user = AuthHelper.send('get_user_by_username', @agent.id, true)
      expect(user).to eq(@agent)
    end

    it 'returns nil when allow_inactive_user is false and user is inactive but alive' do
      @agent.active = false
      @agent.save
      user = AuthHelper.send('get_user_by_username', @agent.id, false)
      expect(user).to be_nil
    end

    it 'returns user when allow_inactive_user is false but user is active and alive' do
      @agent.active = true
      @agent.save
      user = AuthHelper.send('get_user_by_username', @agent.id, false)
      expect(user).to eq(@agent)
    end

    it 'returns nil when allow_inactive_user is nil and user is inactive but alive' do
      @agent.active = false
      @agent.save
      user = AuthHelper.send('get_user_by_username', @agent.id, nil)
      expect(user).to be_nil
    end

    it 'returns user when allow_inactive_user is nil but user is active and alive' do
      @agent.active = true
      @agent.save
      user = AuthHelper.send('get_user_by_username', @agent.id, nil)
      expect(user).to eq(@agent)
    end

    it 'returns nil when user is not alive (deleted)' do
      @agent.active = true
      @agent.deleted = true
      @agent.save
      user = AuthHelper.send('get_user_by_username', @agent.id, true)
      expect(user).to be_nil
    end

    it 'returns nil when user is not alive (blocked)' do
      @agent.active = true
      @agent.blocked = true
      @agent.save
      user = AuthHelper.send('get_user_by_username', @agent.id, true)
      expect(user).to be_nil
    end

    it 'returns nil when user is not alive (deleted and blocked)' do
      @agent.active = true
      @agent.deleted = true
      @agent.blocked = true
      @agent.save
      user = AuthHelper.send('get_user_by_username', @agent.id, true)
      expect(user).to be_nil
    end

    it 'returns nil when username is nil' do
      user = AuthHelper.send('get_user_by_username', nil, true)
      expect(user).to be_nil
    end

    it 'returns nil when username is empty string' do
      user = AuthHelper.send('get_user_by_username', '', true)
      expect(user).to be_nil
    end

    it 'finds user by email when username contains @' do
      user = AuthHelper.send('get_user_by_username', @agent.email, true)
      expect(user).to eq(@agent)
    end

    it 'finds user by id when username does not contain @' do
      user = AuthHelper.send('get_user_by_username', @agent.id.to_s, true)
      expect(user).to eq(@agent)
    end

    it 'returns nil when user with given id does not exist' do
      non_existent_id = 999999
      user = AuthHelper.send('get_user_by_username', non_existent_id, true)
      expect(user).to be_nil
    end

    it 'returns nil when user with given email does not exist' do
      non_existent_email = 'nonexistent@example.com'
      user = AuthHelper.send('get_user_by_username', non_existent_email, true)
      expect(user).to be_nil
    end

    it 'returns nil when user is deleted and inactive' do
      @agent.active = false
      @agent.deleted = true
      @agent.save
      user = AuthHelper.send('get_user_by_username', @agent.id, true)
      expect(user).to be_nil
    end

    it 'returns nil when user is blocked and inactive' do
      @agent.active = false
      @agent.blocked = true
      @agent.save
      user = AuthHelper.send('get_user_by_username', @agent.id, true)
      expect(user).to be_nil
    end

    it 'finds user by id when passed as integer' do
      user = AuthHelper.send('get_user_by_username', @agent.id, true)
      expect(user).to eq(@agent)
    end

    it 'finds user by email regardless of case' do
      user = AuthHelper.send('get_user_by_username', @agent.email.upcase, true)
      expect(user).to eq(@agent)
    end

    it 'returns nil when username is random string that does not match email or id' do
      user = AuthHelper.send('get_user_by_username', 'abc123xyz', true)
      expect(user).to be_nil
    end
  end

  # Test cases for api/lib/auth_helper.rb
  context '#get_email_user' do
    before do
      @agent = add_test_agent(@account)
      @account.make_current
    end

    it 'authenticates user with regular password and logs authentication attempt' do
      @agent.deleted = false
      @agent.save!

      allow(User).to receive(:find_by_user_emails).with(@agent.email).and_return(@agent)
      allow(Rails.logger).to receive(:info)
      allow(@account).to receive(:freshid_integration_enabled?).and_return(false)
      allow(@agent).to receive(:valid_password?).and_return(true)
      allow(@agent).to receive(:update_failed_login_count)

      result = AuthHelper.send('get_email_user', @agent.email, 'password123', '127.0.0.1')

      expect(Rails.logger).to have_received(:info).with("Basic Auth Used - Account: #{@account.id} - User: #{@agent.id}")
      expect(@account).to have_received(:freshid_integration_enabled?)
      expect(@agent).to have_received(:valid_password?).with('password123')
      expect(@agent).to have_received(:update_failed_login_count).with(true, @agent.email, '127.0.0.1')
      expect(result).to be_nil
    end

    it 'authenticates user with freshid password when freshid integration is enabled' do
      allow(User).to receive(:find_by_user_emails).with(@agent.email).and_return(@agent)
      allow(Rails.logger).to receive(:info)
      allow(@account).to receive(:freshid_integration_enabled?).and_return(true)
      allow(@agent).to receive(:valid_freshid_password?).with('freshid_password').and_return(true)
      allow(@agent).to receive(:update_failed_login_count)

      @agent.deleted = false
      @agent.save!

      result = AuthHelper.send('get_email_user', @agent.email, 'freshid_password', '192.168.1.1')

      expect(@account).to have_received(:freshid_integration_enabled?)
      expect(@agent).to have_received(:valid_freshid_password?).with('freshid_password')
      expect(@agent).to have_received(:update_failed_login_count).with(true, @agent.email, '192.168.1.1')
      expect(result).to be_nil
    end

    it 'returns nil when user is not found' do
      allow(User).to receive(:find_by_user_emails).with('nonexistent@example.com').and_return(nil)
      allow(Rails.logger).to receive(:info)

      result = AuthHelper.send('get_email_user', 'nonexistent@example.com', 'password', '127.0.0.1')

      expect(result).to be_nil
      expect(Rails.logger).to have_received(:info).with("Basic Auth Used - Account: #{@account.id} - User: ")
    end

    it 'returns nil when user is deleted' do
      @agent.deleted = true
      @agent.save!
      allow(User).to receive(:find_by_user_emails).with(@agent.email).and_return(@agent)
      allow(Rails.logger).to receive(:info)

      result = AuthHelper.send('get_email_user', @agent.email, 'password', '127.0.0.1')

      expect(result).to be_nil
      expect(Rails.logger).to have_received(:info).with("Basic Auth Used - Account: #{@account.id} - User: #{@agent.id}")
    end

    it 'handles invalid password correctly' do
      allow(User).to receive(:find_by_user_emails).with(@agent.email).and_return(@agent)
      allow(Rails.logger).to receive(:info)
      allow(@account).to receive(:freshid_integration_enabled?).and_return(false)
      allow(@agent).to receive(:valid_password?).with('wrong_password').and_return(false)
      allow(@agent).to receive(:update_failed_login_count)

      @agent.deleted = false
      @agent.save!

      result = AuthHelper.send('get_email_user', @agent.email, 'wrong_password', '127.0.0.1')

      expect(@agent).to have_received(:update_failed_login_count).with(false, @agent.email, '127.0.0.1')
      expect(result).to be_nil
    end
  end

  context '#get_token_user database error handling' do
    before do
      @agent = add_test_agent(@account)
      @agent.single_access_token = 'valid_token_123'
      @agent.save!
    end

    it 'handles ActiveRecord::StatementInvalid exception and returns nil' do
      allow(User).to receive(:where).and_raise(ActiveRecord::StatementInvalid.new('Database connection error'))
      allow(Rails.logger).to receive(:error)

      result = AuthHelper.send('get_token_user', 'valid_token_123')

      expect(result).to be_nil
      expect(Rails.logger).to have_received(:error).with('Database connection error')
    end

    it 'handles database connection errors gracefully during token lookup' do
      allow(User).to receive(:where).with(single_access_token: 'error_token').and_raise(ActiveRecord::StatementInvalid.new('Specific DB error'))
      allow(Rails.logger).to receive(:error)

      result = AuthHelper.send('get_token_user', 'error_token')

      expect(result).to be_nil
      expect(Rails.logger).to have_received(:error).with('Specific DB error')
    end

    it 'returns user when no database errors occur' do
      allow(@agent).to receive(:api_key_enabled?).and_return(true)

      result = AuthHelper.send('get_token_user', 'valid_token_123')

      expect(result).to eq(@agent)
    end
  end

  context '#get_integration_auth_user' do
    before do
      @agent = add_test_agent(@account)
      @account.make_current
      @mock_app = double('installed_app', service_authentication: true)
    end

    it 'returns authenticated user when integration service authentication is valid' do
      allow(@account).to receive(:installed_app_data).with('test_channel').and_return(@mock_app)
      allow(AuthHelper).to receive(:check_auth_from_jwt).with('jwt_token').and_return(true)

      @agent.deleted = false
      @agent.blocked = false
      @agent.active = true
      @agent.save!

      result = AuthHelper.send('get_integration_auth_user', 'jwt_token', @agent.id.to_s, 'test_channel')

      expect(result).to eq(@agent)
    end

    it 'returns nil when service authentication is disabled for the app' do
      @mock_app = double('installed_app', service_authentication: false)
      allow(@account).to receive(:installed_app_data).with('test_channel').and_return(@mock_app)

      result = AuthHelper.send('get_integration_auth_user', 'jwt_token', @agent.id.to_s, 'test_channel')

      expect(result).to be_nil
    end

    it 'returns nil when JWT authentication fails' do
      allow(@account).to receive(:installed_app_data).with('test_channel').and_return(@mock_app)
      allow(AuthHelper).to receive(:check_auth_from_jwt).with('invalid_jwt').and_return(false)

      result = AuthHelper.send('get_integration_auth_user', 'invalid_jwt', @agent.id.to_s, 'test_channel')

      expect(result).to be_nil
    end

    it 'returns nil when user is not found' do
      allow(@account).to receive(:installed_app_data).with('test_channel').and_return(@mock_app)
      allow(AuthHelper).to receive(:check_auth_from_jwt).with('jwt_token').and_return(true)
      allow(@account.users).to receive(:find_by).with(id: 'nonexistent_id').and_return(nil)

      result = AuthHelper.send('get_integration_auth_user', 'jwt_token', 'nonexistent_id', 'test_channel')

      expect(result).to be_nil
    end

    it 'returns nil when user is deleted' do
      @agent.deleted = true
      @agent.save!
      allow(@account).to receive(:installed_app_data).with('test_channel').and_return(@mock_app)
      allow(AuthHelper).to receive(:check_auth_from_jwt).with('jwt_token').and_return(true)
      allow(@account.users).to receive(:find_by).with(id: @agent.id.to_s).and_return(@agent)

      result = AuthHelper.send('get_integration_auth_user', 'jwt_token', @agent.id.to_s, 'test_channel')

      expect(result).to be_nil
    end

    it 'returns nil when user is blocked' do
      @agent.blocked = true
      @agent.save!
      allow(@account).to receive(:installed_app_data).with('test_channel').and_return(@mock_app)
      allow(AuthHelper).to receive(:check_auth_from_jwt).with('jwt_token').and_return(true)
      allow(@account.users).to receive(:find_by).with(id: @agent.id.to_s).and_return(@agent)

      result = AuthHelper.send('get_integration_auth_user', 'jwt_token', @agent.id.to_s, 'test_channel')

      expect(result).to be_nil
    end

    it 'returns nil when user is inactive' do
      @agent.active = false
      @agent.save!
      allow(@account).to receive(:installed_app_data).with('test_channel').and_return(@mock_app)
      allow(AuthHelper).to receive(:check_auth_from_jwt).with('jwt_token').and_return(true)
      allow(@account.users).to receive(:find_by).with(id: @agent.id.to_s).and_return(@agent)

      result = AuthHelper.send('get_integration_auth_user', 'jwt_token', @agent.id.to_s, 'test_channel')

      expect(result).to be_nil
    end
  end

  context '#validate_fid_token error handling' do
    it 'handles JWT decoding errors and returns false' do
      allow(AuthHelper).to receive(:get_decoded_jwt_token).and_raise(StandardError.new('Invalid token format'))
      allow(Rails.logger).to receive(:error)

      result = AuthHelper.send('validate_fid_token', 'invalid_token')

      expect(result).to be false
      expect(Rails.logger).to have_received(:error).with('Error while authenticating - Invalid token format for FrsshId token validation')
    end

    it 'logs authentication errors and returns false when token validation fails' do
      allow(AuthHelper).to receive(:get_decoded_jwt_token).and_raise(RuntimeError.new('Specific rescue error'))
      allow(Rails.logger).to receive(:error)

      result = AuthHelper.send('validate_fid_token', 'rescue_test_token')

      expect(result).to be false
      expect(Rails.logger).to have_received(:error).with('Error while authenticating - Specific rescue error for FrsshId token validation')
    end

    it 'handles secret retrieval errors and returns false' do
      allow(AuthHelper).to receive(:get_decoded_jwt_token).and_return({ 'kid' => 'test_kid' })
      allow(AuthHelper).to receive(:retrieve_fid_secret_from_cache).and_raise(StandardError.new('Secret not found'))
      allow(Rails.logger).to receive(:error)

      result = AuthHelper.send('validate_fid_token', 'valid_token_format')

      expect(result).to be false
      expect(Rails.logger).to have_received(:error).with('Error while authenticating - Secret not found for FrsshId token validation')
    end

    it 'handles JWT decode errors and returns false' do
      allow(AuthHelper).to receive(:get_decoded_jwt_token).and_return({ 'kid' => 'test_kid' })
      allow(AuthHelper).to receive(:retrieve_fid_secret_from_cache).and_return({ 'n' => 'test_n', 'e' => 'test_e' })
      allow(AuthHelper).to receive(:get_pub_key).and_return(double('public_key'))
      allow(JWT).to receive(:decode).and_raise(JWT::DecodeError.new('JWT decode failed'))
      allow(Rails.logger).to receive(:error)

      result = AuthHelper.send('validate_fid_token', 'jwt_decode_error_token')

      expect(result).to be false
      expect(Rails.logger).to have_received(:error).with('Error while authenticating - JWT decode failed for FrsshId token validation')
    end

    it 'returns decoded JWT when validation succeeds' do
      decoded_token = [{ 'sub' => 'user123', 'exp' => Time.now.to_i + 3600 }]
      allow(AuthHelper).to receive(:get_decoded_jwt_token).and_return({ 'kid' => 'test_kid' })
      allow(AuthHelper).to receive(:retrieve_fid_secret_from_cache).and_return({ 'n' => 'test_n', 'e' => 'test_e' })
      allow(AuthHelper).to receive(:get_pub_key).and_return(double('public_key'))
      allow(JWT).to receive(:decode).and_return(decoded_token)

      result = AuthHelper.send('validate_fid_token', 'valid_token')

      expect(result).to eq(decoded_token)
    end
  end

  context '#build_iam_jwt_with_bearer' do
    before do
      @agent = add_test_agent(@account)
    end

    it 'formats JWT token with Bearer prefix for IAM authentication' do
      mock_jwt = 'mocked.jwt.token.for.iam.bearer.test'
      allow(AuthHelper).to receive(:build_iam_jwt).with('line159_client', @agent).and_return(mock_jwt)

      result = AuthHelper.send('build_iam_jwt_with_bearer', 'line159_client', @agent)

      expect(result).to eq("Bearer #{mock_jwt}")
      expect(result).to start_with('Bearer ')
    end

    it 'creates bearer token with different client parameters' do
      mock_jwt = 'different.jwt.token'
      allow(AuthHelper).to receive(:build_iam_jwt).with('different_client', @agent).and_return(mock_jwt)

      result = AuthHelper.send('build_iam_jwt_with_bearer', 'different_client', @agent)

      expect(result).to eq("Bearer #{mock_jwt}")
    end

    it 'handles missing build_iam_jwt method gracefully' do
      expect do
        AuthHelper.send('build_iam_jwt_with_bearer', 'test_client', @agent)
      end.to raise_error(NoMethodError, /undefined method.*build_iam_jwt/)
    end
  end

  after { nil }
end

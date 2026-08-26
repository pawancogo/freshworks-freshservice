# frozen_string_literal: true
require 'spec_helper'

RSpec.describe MobileLoginController, type: :controller, v2_controller: true do
  include ControllerTestHelper
  include Itil::ItilModuleHelper
  include MobileHelper

  before { setup }

  context 'login_auth_token api' do

   it 'should return 401 when access_token is not present' do
     post :login_auth_token, format: 'json', params: { id: '123' }
     expect(response).to have_http_status(:unauthorized)
   end

   it 'should return 401 when id is not present' do
     post :login_auth_token, format: 'json', params: { access_token: '123' }
     expect(response).to have_http_status(:unauthorized)
   end

   it 'should return 401 when access_token is invalid' do
     allow(AuthHelper).to receive(:validate_mobile_access_token).and_return(:false)
     post :login_auth_token, format: 'json', params: { id: '123', access_token: '123', expires_in: 123 }
     expect(response).to have_http_status(:unauthorized)
   end

   it 'should return 401 when user is not found' do
       user = @account.users.order(:id).first
       allow(AuthHelper).to receive(:validate_mobile_access_token).and_return(:true)
       allow(controller).to receive(:get_expires_in_from_access_token).and_return(123)
       allow_any_instance_of(Account).to receive(:users).and_return([nil])
       allow(user).to receive(:freshid_uuid).and_return(nil)
       post :login_auth_token, format: 'json', params: { id: '123' }
       expect(response).to have_http_status(:unauthorized)
     end

   it 'should return 401 when freshid_uuid is not found' do
     user = @account.users.order(:id).first
     allow(AuthHelper).to receive(:validate_mobile_access_token).and_return(:true)
     allow(controller).to receive(:get_expires_in_from_access_token).and_return(123)
     allow_any_instance_of(Account).to receive(:users).and_return([user])
     allow(user).to receive(:freshid_uuid).and_return(nil)
     post :login_auth_token, format: 'json', params: { id: '123'}
     expect(response).to have_http_status(:unauthorized)
   end

   it 'should return 401 when user is found and not valid' do
     allow(AuthHelper).to receive(:validate_mobile_access_token).and_return(true)
     allow(controller).to receive(:get_expires_in_from_access_token).and_return(123)
     user = @account.users.order(:id).first
     allow(controller).to receive(:validate_mobile_auth_params).and_return(true)
     allow(user).to receive(:valid_user?).and_return(false)
     allow_any_instance_of(Account).to receive(:users).and_return([user])
     allow(user).to receive(:freshid_uuid).and_return('123')
     post :login_auth_token, format: 'json', params: { id: '123'}
     expect(response).to have_http_status(:unauthorized)
   end

   it 'should return 401 when user is not found' do
       allow(AuthHelper).to receive(:validate_mobile_access_token).and_return(true)
       allow(controller).to receive(:get_expires_in_from_access_token).and_return(123)
       user = @account.users.order(:id).first
       allow(user).to receive(:valid_user?).and_return(true)
       allow(controller).to receive(:validate_mobile_auth_params).and_return(true)
       allow(user).to receive(:freshid_uuid).and_return('123')
       allow_any_instance_of(Account).to receive(:users).and_return([nil])
       post :login_auth_token, format: 'json', params: { id: '123'}
       expect(response).to have_http_status(:unauthorized)
     end

   it 'should return 401 when user session is nil' do
    allow(AuthHelper).to receive(:validate_mobile_access_token).and_return(true)
    allow(controller).to receive(:get_expires_in_from_access_token).and_return(123)
    user = @account.users.order(:id).first
    allow(user).to receive(:valid_user?).and_return(true)
    allow(controller).to receive(:validate_mobile_auth_params).and_return(true)
    allow(user).to receive(:freshid_uuid).and_return('123')
    allow_any_instance_of(Account).to receive(:users).and_return([user])
    allow_any_instance_of(UserSession).to receive(:save).and_return(nil)
    post :login_auth_token, format: 'json', params: { id: '123' }
    expect(response).to have_http_status(:unauthorized)
  end

   it 'should return 401 when current_account is not present' do
     allow(AuthHelper).to receive(:validate_mobile_access_token).and_return(true)
     allow(controller).to receive(:get_expires_in_from_access_token).and_return(123)
     user = @account.users.order(:id).first
     allow_any_instance_of(Account).to receive(:present?).and_return(false)
     allow_any_instance_of(Account).to receive(:users).and_return([user])
     allow(user).to receive(:freshid_uuid).and_return('123')
     post :login_auth_token, format: 'json', params: { id: '123'}
     expect(response).to have_http_status(:unauthorized)
   end

   it 'should return 401 when params are empty' do
     allow(AuthHelper).to receive(:validate_mobile_access_token).and_return(true)
     allow(controller).to receive(:get_expires_in_from_access_token).and_return(123)
     user = @account.users.order(:id).first
     allow_any_instance_of(Account).to receive(:users).and_return([user])
     allow(user).to receive(:freshid_uuid).and_return('123')
     post :login_auth_token, format: 'json', params: { }
     expect(response).to have_http_status(:unauthorized)
   end

   it 'should return 401 when access token expiry is nil' do
       allow(AuthHelper).to receive(:validate_mobile_access_token).and_return(true)
       allow(AuthHelper).to receive(:get_decoded_jwt_token).and_return('')
       allow(AuthHelper).to receive(:validate_fid_oauth_token).and_return(nil)
       user = @account.users.order(:id).first
       allow_any_instance_of(Account).to receive(:users).and_return([user])
       allow(user).to receive(:freshid_uuid).and_return('123')
       post :login_auth_token, format: 'json', params: { id: '123', access_token: '123'}
       expect(response).to have_http_status(:unauthorized)
     end

   it 'should return 401 when access token expiry is access token not have expiry' do
     allow(AuthHelper).to receive(:validate_mobile_access_token).and_return(true)
     allow(AuthHelper).to receive(:get_decoded_jwt_token).and_return('')
     allow(AuthHelper).to receive(:validate_fid_oauth_token).and_return([
      {
        'exp' => nil
      }
     ])
     user = @account.users.order(:id).first
     allow_any_instance_of(Account).to receive(:users).and_return([user])
     allow(user).to receive(:freshid_uuid).and_return('123')
     post :login_auth_token, format: 'json', params: { id: '123', access_token: '123'}
     expect(response).to have_http_status(:unauthorized)
   end

   it 'should return 401 when validate_mobile_access_token is false' do
       allow(AuthHelper).to receive(:validate_mobile_access_token).and_return(false)
       user = @account.users.order(:id).first
       allow_any_instance_of(Account).to receive(:users).and_return([user])
       allow(user).to receive(:freshid_uuid).and_return('123')
       post :login_auth_token, format: 'json', params: { id: '123', access_token: '123'}
       expect(response).to have_http_status(:unauthorized)
     end

   it 'should return 401 when user session not created' do
     user = @account.users.order(:id).first
     allow_any_instance_of(UserSession).to receive(:save).and_return(nil)
     allow_any_instance_of(Account).to receive(:users).and_return([user])
     allow(user).to receive(:freshid_uuid).and_return('123')
     post :login_auth_token, format: 'json', params: { }
     expect(response).to have_http_status(:unauthorized)
   end

   it 'should return 401 when user is valid and mobile_persistent_token is nil and not saved' do
       allow(AuthHelper).to receive(:validate_mobile_access_token).and_return(true)
       allow(AuthHelper).to receive(:get_decoded_jwt_token).and_return('')
       allow(AuthHelper).to receive(:validate_fid_oauth_token).and_return([
        {
          'exp' => 123
        }
       ])
       user = @account.users.order(:id).first
       account = current_account.make_current
       allow(Account).to receive(:current).and_return(account)
       allow(controller).to receive(:current_user).and_return(user)
       allow(user).to receive(:valid_user?).and_return(true)
       allow_any_instance_of(Account).to receive(:users).and_return([user])
       allow_any_instance_of(Account).to receive(:freshid_phase3_enabled?).and_return(true)
       allow(user).to receive(:freshid_uuid).and_return('123')
       allow_any_instance_of(UserSession).to receive(:save).and_return(true)
       allow(controller).to receive(:session).and_return({ session_id: 'mock_session_id' })
       allow_any_instance_of(UserSession).to receive(:record).and_return(user)
       allow(UserUpdateService).to receive(:new).and_return(double(call: nil, user: nil))
       post :login_auth_token, format: 'json', params: { id: '123', access_token: '123'}
       expect(response).to have_http_status(:unauthorized)
     end

   it 'should return 200 when user is valid and mobile_persistent_token is nil' do
     allow(AuthHelper).to receive(:validate_mobile_access_token).and_return(true)
     allow(controller).to receive(:get_expires_in_from_access_token).and_return(123)
     user = @account.users.order(:id).first
     account = current_account.make_current
     allow_any_instance_of(Account).to receive(:current).and_return(account)
     allow(controller).to receive(:current_user).and_return(user)
     allow(user).to receive(:valid_user?).and_return(true)
     allow_any_instance_of(Account).to receive(:users).and_return([user])
     allow_any_instance_of(Account).to receive(:freshid_phase3_enabled?).and_return(true)
     allow(user).to receive(:freshid_uuid).and_return('123')
     allow_any_instance_of(UserSession).to receive(:save).and_return(true)
     allow(controller).to receive(:session).and_return({ session_id: 'mock_session_id' })
     allow_any_instance_of(UserSession).to receive(:record).and_return(user)
     post :login_auth_token, format: 'json', params: { id: '123', access_token: '123'}
     expect(response).to have_http_status(:ok)
     resp = JSON.parse(response.body)
     expect(resp['token']).to eq(user.mobile_auth_token_v2)
     expect(resp['email']).to eq(user.email)
     expect(resp['is_agent']).to eq(user.agent?)
     expect(resp['requester_name']).to eq(user.name)
     expect(resp['account_id']).to eq(user.account_id)
   end

   it 'should return 200 when user is valid and mobile_persistent_token is present and expires_in is within mobile_persistent_token' do
    allow(AuthHelper).to receive(:validate_mobile_access_token).and_return(true)
    allow(controller).to receive(:get_expires_in_from_access_token).and_return(10)
    user = @account.users.order(:id).first
    allow(controller).to receive(:current_user).and_return(user)
    allow_any_instance_of(User).to receive(:mobile_persistent_token).and_return('token:15')
    allow_any_instance_of(Account).to receive(:freshid_phase3_enabled?).and_return(true)
    allow(user).to receive(:valid_user?).and_return(true)
    allow_any_instance_of(Account).to receive(:users).and_return([user])
    allow(user).to receive(:freshid_uuid).and_return('123')
    allow(controller).to receive(:current_portal).and_return(nil)
    allow_any_instance_of(UserSession).to receive(:save).and_return(true)
    allow(controller).to receive(:session).and_return({ session_id: 'mock_session_id' })
    allow_any_instance_of(UserSession).to receive(:record).and_return(user)
    post :login_auth_token, format: 'json', params: { id: '123', access_token: '123'}
    expect(response).to have_http_status(:ok)
    resp = JSON.parse(response.body)
    expect(resp['token']).to eq(user.mobile_auth_token_v2)
    expect(resp['email']).to eq(user.email)
    expect(resp['is_agent']).to eq(user.agent?)
    expect(resp['requester_name']).to eq(user.name)
    expect(resp['account_id']).to eq(user.account_id)
  end

   it 'should return 200 when user is valid and mobile_persistent_token is present and expires_in greater then mobile_persistent_token' do
       allow(AuthHelper).to receive(:validate_mobile_access_token).and_return(true)
       allow(controller).to receive(:get_expires_in_from_access_token).and_return(30)
       user = @account.users.order(:id).first
       product_token = user.mobile_auth_token_v2
       allow(controller).to receive(:current_user).and_return(user)
       allow(user).to receive(:valid_user?).and_return(true)
       allow_any_instance_of(User).to receive(:mobile_persistent_token).and_return('token:15')
       allow_any_instance_of(Account).to receive(:users).and_return([user])
       allow(user).to receive(:freshid_uuid).and_return('123')
       allow_any_instance_of(UserSession).to receive(:save).and_return(true)
       allow(controller).to receive(:session).and_return({ session_id: 'mock_session_id' })
       allow_any_instance_of(UserSession).to receive(:record).and_return(user)
       post :login_auth_token, format: 'json', params: { id: '123', access_token: '123'}
       expect(response).to have_http_status(:ok)
       resp = JSON.parse(response.body)
       expect(resp['token']).to eq(user.mobile_auth_token_v2)
       expect(resp['token']).not_to eq(product_token)
       expect(resp['email']).to eq(user.email)
       expect(resp['is_agent']).to eq(user.agent?)
       expect(resp['requester_name']).to eq(user.name)
       expect(resp['account_id']).to eq(user.account_id)
     end

 end

  context 'logout api' do

   it 'should logout user return 401 when current_user is nil' do
     stub_private_api
     @user = @account.users.order(:id).first
     api_login(@user)
     allow(controller).to receive(:current_user).and_return(nil)
     post :logout, format: 'json'
     expect(response).to have_http_status(:unauthorized)
   end

   it 'should logout user return 401 when user_update_obj is nil' do
      stub_private_api
      @user = @account.users.order(:id).first
      api_login(@user)
      user = @account.users.order(:id).first
      allow(controller).to receive(:current_user).and_return(user)
      allow(UserUpdateService).to receive(:new).and_return(double(call: nil, user: nil))
      post :logout, format: 'json'
      expect(response).to have_http_status(:unauthorized)
    end

   it 'should logout user return 200 when user_update_obj is present' do
     stub_private_api
     @user = @account.users.order(:id).first
     api_login(@user)
     allow(controller).to receive(:current_user).and_return(@user)
     allow(UserUpdateService).to receive(:new).and_return(UserUpdateService.new({ user_params: { mobile_persistent_token: nil }, user_id: @user.id }))
     post :logout, params: construct_params({}), format: 'json'
     expect(response).to have_http_status(:ok)
   end

   it 'should logout user return 401 when user password is changed' do
     stub_private_api
     user = @account.users.order(:id).first
     persistent_token = SecureRandom.hex(32)
     user.update_column(:mobile_persistent_token, persistent_token)

     api_login(user)

     # Change password - this invalidates mobile_access_token_v2 and mobile_jwt_secret_v2
     user.password = 'NewPassword123!'
     user.password_confirmation = 'NewPassword123!'
     user.save!
     user.reload

     # After password change, current_user becomes nil due to invalid JWT secret
     allow(controller).to receive(:current_user).and_return(nil)

     post :logout, format: 'json'
     expect(response).to have_http_status(:unauthorized)
   end
 end

end

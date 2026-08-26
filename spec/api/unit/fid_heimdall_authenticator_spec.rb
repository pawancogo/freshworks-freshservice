# frozen_string_literal: true

require 'spec_helper'
RSpec.describe FsApi::Auth, type: :service do
  include JwtTestHelper
  before_all do
    @account = create_test_account
  end

  context 'fid heimdall server side session mgmt cases' do

    it 'should authenticate user with valid headers' do
      headers = {
        'X-FW-AUTH-USER-ID' => @account.users.first.id,
        'X-FW-AUTH-ORG-ID' => @account.id.to_s,
        'X-FW-AUTH-DOMAIN' => @account.domain,
        'X-FW-AUTH-USER-EMAIL' => @account.users.first.email,
        'X-FW-HEIMDALL-STATUS' => FsApi::Auth::FreshidHeimdallAuthentication::HEIMDALL_STATUS_HEADER_SUCCESS,
        'X-FW-Authorization' => 'Token'
      }
      allow(AuthHelper).to receive(:get_user_by_fid_uid).and_return(@account.users.first)
      allow(AuthHelper).to receive(:valid_organisation_by_id?).and_return(true)
      allow_any_instance_of(FsApi::Auth::FreshidHeimdallAuthentication).to receive(:assumed_user?).and_return(false)
      authenticator = FsApi::Auth::FreshidHeimdallAuthentication.new(headers, {})
      user = authenticator.authenticate
      expect(user).to eq(@account.users.first)
    end
    it 'should return nil for invalid headers' do
      headers = {
        'X-FW-AUTH-USER-ID' => '',
        'X-FW-AUTH-ORG-ID' => '',
        'X-FW-AUTH-DOMAIN' => '',
        'X-FW-AUTH-USER-EMAIL' => '',
        'X-FW-HEIMDALL-STATUS' => ''
      }
      authenticator = FsApi::Auth::FreshidHeimdallAuthentication.new(headers, {})
      user = authenticator.authenticate
      expect(user).to be_nil
    end
    it 'should return nil for invalid status' do
      headers = {
        'X-FW-AUTH-USER-ID' => @account.users.first.id,
        'X-FW-AUTH-ORG-ID' => @account.id.to_s,
        'X-FW-AUTH-DOMAIN' => @account.domain,
        'X-FW-AUTH-USER-EMAIL' => @account.users.first.email,
        'X-FW-HEIMDALL-STATUS' => 'FAILED',
        'X-FW-Authorization' => 'Token'
      }
      authenticator = FsApi::Auth::FreshidHeimdallAuthentication.new(headers, {})
      user = authenticator.authenticate
      expect(user).to be_nil
    end
    it 'should return nil for invalid org id' do
      headers = {
        'X-FW-AUTH-USER-ID' => @account.users.first.freshid_user_id,
        'X-FW-AUTH-ORG-ID' => 'invalid_org_id',
        'X-FW-AUTH-DOMAIN' => @account.domain,
        'X-FW-AUTH-USER-EMAIL' => @account.users.first.email,
        'X-FW-HEIMDALL-STATUS' => FsApi::Auth::FreshidHeimdallAuthentication::HEIMDALL_STATUS_HEADER_SUCCESS,
        'X-FW-Authorization' => 'Token'
      }
      authenticator = FsApi::Auth::FreshidHeimdallAuthentication.new(headers, {})
      user = authenticator.authenticate
      expect(user).to be_nil
    end
    it 'should return nil for invalid user id' do
      headers = {
        'X-FW-AUTH-USER-ID' => 'invalid_user_id',
        'X-FW-AUTH-ORG-ID' => @account.id.to_s,
        'X-FW-AUTH-DOMAIN' => @account.domain,
        'X-FW-AUTH-USER-EMAIL' => @account.users.first.email,
        'X-FW-HEIMDALL-STATUS' => FsApi::Auth::FreshidHeimdallAuthentication::HEIMDALL_STATUS_HEADER_SUCCESS,
        'X-FW-Authorization' => 'Token'
      }
      authenticator = FsApi::Auth::FreshidHeimdallAuthentication.new(headers, {})
      user = authenticator.authenticate
      expect(user).to be_nil
    end
    it 'should return user when assumed user is present in cookies' do
      headers = {
        'X-FW-AUTH-USER-ID' => @account.users.first.freshid_user_id,
        'X-FW-AUTH-ORG-ID' => @account.id.to_s,
        'X-FW-AUTH-DOMAIN' => @account.domain,
        'X-FW-AUTH-USER-EMAIL' => @account.users.first.email,
        'X-FW-HEIMDALL-STATUS' => FsApi::Auth::FreshidHeimdallAuthentication::HEIMDALL_STATUS_HEADER_SUCCESS,
        'X-FW-Authorization' => 'Token'
      }
      assumed_user = @account.users.last
      cookies = double(signed: { assumed_user: assumed_user.id })
      authenticator = FsApi::Auth::FreshidHeimdallAuthentication.new(headers, cookies)
      allow_any_instance_of(FsApi::Auth::FreshidHeimdallAuthentication).to receive(:fetch_original_user).and_return(@account.users.first)
      allow_any_instance_of(FsApi::Auth::FreshidHeimdallAuthentication).to receive(:freshid_heimdall_authenticable?).and_return(true)
      user = authenticator.authenticate
      expect(user).to eq(assumed_user)
    end
    it 'should return nil when assumed user is not present in cookies' do
      headers = {
        'X-FW-AUTH-USER-ID' => @account.users.first.freshid_user_id,
        'X-FW-AUTH-ORG-ID' => @account.id.to_s,
        'X-FW-AUTH-DOMAIN' => @account.domain,
        'X-FW-AUTH-USER-EMAIL' => @account.users.first.email,
        'X-FW-HEIMDALL-STATUS' => FsApi::Auth::FreshidHeimdallAuthentication::HEIMDALL_STATUS_HEADER_SUCCESS,
        'X-FW-Authorization' => 'Token'
      }
      cookies = double(signed: { assumed_user: '00000999' })
      authenticator = FsApi::Auth::FreshidHeimdallAuthentication.new(headers, cookies)
      allow_any_instance_of(FsApi::Auth::FreshidHeimdallAuthentication).to receive(:fetch_original_user).and_return(@account.users.first)
      allow_any_instance_of(FsApi::Auth::FreshidHeimdallAuthentication).to receive(:assumed_user?).and_return(true)
      allow_any_instance_of(FsApi::Auth::FreshidHeimdallAuthentication).to receive(:freshid_heimdall_authenticable?).and_return(true)
      user = authenticator.authenticate
      expect(user).to be_nil
    end
    it 'should return nil when user is not found' do
      headers = {
        'X-FW-AUTH-USER-ID' => 'non_existent_user_id',
        'X-FW-AUTH-ORG-ID' => @account.id.to_s,
        'X-FW-AUTH-DOMAIN' => @account.domain,
        'X-FW-AUTH-USER-EMAIL' => @account.users.first.email,
        'X-FW-HEIMDALL-STATUS' => FsApi::Auth::FreshidHeimdallAuthentication::HEIMDALL_STATUS_HEADER_SUCCESS,
        'X-FW-Authorization' => 'Token'
      }
      authenticator = FsApi::Auth::FreshidHeimdallAuthentication.new(headers, {})
      user = authenticator.authenticate
      expect(user).to be_nil
    end

    it 'should return nil when user id is not send' do
      headers = {
        'X-FW-AUTH-ORG-ID' => @account.id.to_s,
        'X-FW-AUTH-DOMAIN' => @account.domain,
        'X-FW-AUTH-USER-EMAIL' => @account.users.first.email,
        'X-FW-HEIMDALL-STATUS' => FsApi::Auth::FreshidHeimdallAuthentication::HEIMDALL_STATUS_HEADER_SUCCESS,
        'X-FW-Authorization' => 'Token'
      }
      authenticator = FsApi::Auth::FreshidHeimdallAuthentication.new(headers, {})
      allow_any_instance_of(FsApi::Auth::FreshidHeimdallAuthentication).to receive(:assumed_user?).and_return(false)
      allow_any_instance_of(FsApi::Auth::FreshidHeimdallAuthentication).to receive(:freshid_heimdall_authenticable?).and_return(true)
      user = authenticator.authenticate
      expect(user).to be_nil
    end

  end
end

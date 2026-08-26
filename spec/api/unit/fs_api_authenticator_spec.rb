# frozen_string_literal: true

require 'spec_helper'
RSpec.describe FsApi::Auth, type: :service do
  include JwtTestHelper
  before_all do
    @account = create_test_account
    @fid_oauth_obj = FsApi::Auth::FidOauthAuthenticator.new('dummy_header', 'dummy_ctrl', 'dummy_acn')
  end

  context 'fid oauth cases' do
    it 'validate_api_scopes - false case' do
      current_scopes = %w[freshservice.tickets.dummy freshdesk.tickets.write freshchat.converstation.read]
      resp = @fid_oauth_obj.send('validate_api_scopes', current_scopes, '/tickets', 'GET')
      expect(resp).to be_falsey
    end
    it 'validate_api_scopes - true case' do
      current_scopes = %w[freshservice.tickets.view freshdesk.tickets.write freshchat.converstation.read]
      resp = @fid_oauth_obj.send('validate_api_scopes', current_scopes, '/tickets', 'GET')
      expect(resp).to be_truthy
    end
    it 'get_required_scopes - controller blank case' do
      resp = @fid_oauth_obj.send('get_required_scopes', '', 'index')
      expect(resp).to be_empty
    end
    it 'get_required_scopes - method blank case' do
      resp = @fid_oauth_obj.send('get_required_scopes', 'dummy', '')
      expect(resp).to be_empty
    end
    it 'check path and method are initialized properly - with id' do
      fid_oauth_object = FsApi::Auth::FidOauthAuthenticator.new('dummy_header', '/api/v2/tickets/123', 'GET')
      expect(fid_oauth_object.method).to eq('GET')
      expect(fid_oauth_object.path).to eq('/tickets/[id]')
    end
    it 'check path and method are initialized properly - without id' do
      fid_oauth_object = FsApi::Auth::FidOauthAuthenticator.new('dummy_header', '/api/v2/tickets', 'GET')
      expect(fid_oauth_object.method).to eq('GET')
      expect(fid_oauth_object.path).to eq('/tickets')
    end
    it 'check path and method are initialized properly - with trailing slash' do
      fid_oauth_object = FsApi::Auth::FidOauthAuthenticator.new('dummy_header', '/api/v2/tickets/', 'GET')
      expect(fid_oauth_object.method).to eq('GET')
      expect(fid_oauth_object.path).to eq('/tickets')
    end
    it 'check path and method are initialized properly - without api v2' do
      fid_oauth_object = FsApi::Auth::FidOauthAuthenticator.new('dummy_header', '/api/tickets', 'GET')
      expect(fid_oauth_object.method).to eq('GET')
      expect(fid_oauth_object.path).to eq('/api/tickets')
    end
    it 'check path and method are initialized properly - multiple ids and fetch scopes' do
      fid_oauth_object = FsApi::Auth::FidOauthAuthenticator.new('dummy_header', '/api/v2/oncall/ws/1/schedules/2/shifts/211/rosters/override', 'PUT')
      expect(fid_oauth_object.method).to eq('PUT')
      expect(fid_oauth_object.path).to eq('/oncall/ws/[id]/schedules/[id]/shifts/[id]/rosters/override')
      resp = fid_oauth_object.send('get_required_scopes', fid_oauth_object.path, fid_oauth_object.method)
      expect(resp).to eq(['freshservice.oncall.shifts.override'])
    end
    it 'check path and method are initialized properly - with params' do
      fid_oauth_object = FsApi::Auth::FidOauthAuthenticator.new('dummy_header', '/api/v2/tickets/filter?query=test', 'GET')
      expect(fid_oauth_object.method).to eq('GET')
      expect(fid_oauth_object.path).to eq('/tickets/filter')
      resp = fid_oauth_object.send('get_required_scopes', fid_oauth_object.path, fid_oauth_object.method)
      expect(resp).to eq(['freshservice.tickets.view'])
    end
    it 'check path and method are initialized properly - with invalid path and params' do
      fid_oauth_object = FsApi::Auth::FidOauthAuthenticator.new('dummy_header', '?query=test', 'GET')
      expect(fid_oauth_object.method).to eq('GET')
      expect(fid_oauth_object.path).to eq('')
      resp = fid_oauth_object.send('get_required_scopes', fid_oauth_object.path, fid_oauth_object.method)
      expect(resp).to eq([])
    end
  end
end

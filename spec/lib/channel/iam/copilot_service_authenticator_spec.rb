# frozen_string_literal: true

require 'spec_helper'
require Rails.root.to_s.concat('/spec/api/controllers/channel/iam/shared_examples/required_features.rb')

RSpec.describe Channel::Iam::CopilotServiceAuthenticator, type: :model do
  include RolesHelper

  let(:organisation) { Organisation.create(name: Faker::Lorem.word, org_uid: Faker::Lorem.characters(number: 15)) }

  before do
    allow_any_instance_of(Account).to receive(:organisation).and_return(organisation)
  end

  describe '#required_features' do
    include_examples 'required_features', nil, []
  end

  describe '#guest_api?' do
    it 'returns false' do
      expect(described_class.new(nil).guest_api?).to be false
    end
  end

  describe '#public_api?' do
    it 'returns false' do
      expect(described_class.new(nil).public_api?).to be false
    end
  end

  describe '#build_headers' do
    let(:fake_access_token) { 'fake_copilot_jwt_token_123' }
    let(:credentials) { double('Credentials', access_token: fake_access_token) }
    let(:auth_response) { double('AuthResponse', credentials: credentials, is_error: false) }

    before do
      user = add_new_user(@account)
      user.make_current
      allow(::Freshworks::Auth).to receive(:refresh_client_access_token).and_return(auth_response)
    end

    it 'returns x-fw-authorization header with Bearer token' do
      headers = described_class.new(nil).build_headers
      expect(headers).to have_key('x-fw-authorization')
      expect(headers['x-fw-authorization']).to start_with('Bearer ')
      expect(headers['x-fw-authorization']).to eq("Bearer #{fake_access_token}")
    end

    it 'does not return authorization header' do
      headers = described_class.new(nil).build_headers
      expect(headers).not_to have_key('authorization')
    end
  end

  describe '#request_body' do
    let(:fake_access_token) { 'fake_copilot_jwt_token_456' }
    let(:credentials) { double('Credentials', access_token: fake_access_token) }
    let(:auth_response) { double('AuthResponse', credentials: credentials, is_error: false) }
    let(:user) { add_new_user(@account) }
    let(:freshid_auth) { double('FreshidAuthorization', uid: 'fid-uid-123') }

    before do
      user.make_current
      allow(user).to receive(:freshid_authorization).and_return(freshid_auth)
      allow(::Freshworks::Auth).to receive(:refresh_client_access_token).and_return(auth_response)
    end

    it 'includes correct claims in request body' do
      authenticator = described_class.new(nil)
      request_body = authenticator.send(:request_body)
      claims = request_body[:claims]

      expect(claims[:user_id]).to eq(user.id.to_s)
      expect(claims[:user_email]).to eq(user.email)
      expect(claims[:account_id]).to eq(@account.id.to_s)
      expect(claims[:product]).to eq('freshservice')
      expect(claims[:account_domain]).to eq(@account.full_domain)
      expect(claims[:username]).to eq(user.name)
      expect(claims[:org_id]).to eq(organisation.id.to_s)
      expect(claims[:auth_required]).to be true
    end

    it 'sets type as requester and agent_type_id as nil for non-agent user' do
      authenticator = described_class.new(nil)
      claims = authenticator.send(:request_body)[:claims]

      expect(claims[:type]).to eq('requester')
      expect(claims[:agent_type_id]).to be_nil
    end

    it 'sets type as agent with agent_type_id for agent user' do
      primary_workspace = Workspace.primary_workspace
      test_role = create_role(name: Faker::Lorem.word, privilege_list: %w[manage_tickets])
      ws_info = {
        role: test_role.id,
        workspace_info: [
          { workspace_id: primary_workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, role_type: 2 }] }
        ]
      }
      agent = add_test_esm_agent(@account, ws_info)
      agent.make_current
      allow(agent).to receive(:freshid_authorization).and_return(freshid_auth)

      authenticator = described_class.new(nil)
      claims = authenticator.send(:request_body)[:claims]

      expect(claims[:type]).to eq('agent')
      expect(claims[:agent_type_id]).to eq(agent.agent.agent_type)
    end

    it 'returns nil agent_type_id when agent association is nil' do
      allow(user).to receive(:agent?).and_return(true)
      allow(user).to receive(:agent).and_return(nil)

      authenticator = described_class.new(nil)
      claims = authenticator.send(:request_body)[:claims]

      expect(claims[:type]).to eq('agent')
      expect(claims[:agent_type_id]).to be_nil
    end

    it 'handles nil organisation gracefully' do
      allow_any_instance_of(Account).to receive(:organisation).and_return(nil)

      authenticator = described_class.new(nil)
      claims = authenticator.send(:request_body)[:claims]

      expect(claims[:org_id]).to eq('')
    end
  end

  describe '#construct_privilege_bitmask' do
    it 'returns 0 for user with no privileges' do
      user = add_new_user(@account)
      user.make_current
      bitmask = described_class.new(nil).send(:construct_privilege_bitmask)
      expect(bitmask).to eq('0')
    end

    it 'includes manage_tickets bit for agent with that privilege' do
      primary_workspace = Workspace.primary_workspace
      test_role = create_role(name: Faker::Lorem.word, privilege_list: %w[manage_tickets])
      ws_info = {
        role: test_role.id,
        workspace_info: [
          { workspace_id: primary_workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, role_type: 2 }] }
        ]
      }
      agent = add_test_esm_agent(@account, ws_info)
      agent.make_current

      bitmask = described_class.new(nil).send(:construct_privilege_bitmask)
      manage_tickets_bit = YAML.load_file(Rails.root.join('config/privileges.yml'))[:privileges][:manage_tickets]

      bitmask_int = bitmask.to_i
      expect(bitmask_int).to be > 0
      expect(bitmask_int & (2**manage_tickets_bit)).to eq(2**manage_tickets_bit)
    end
  end

  describe '#fetch_access_token' do
    let(:user) { add_new_user(@account) }

    before { user.make_current }

    it 'raises error when FreshID returns error response' do
      error_response = double('ErrorResponse', is_error: true, error_message: 'invalid_client', credentials: nil)
      allow(::Freshworks::Auth).to receive(:refresh_client_access_token).and_return(error_response)

      authenticator = described_class.new(nil)
      expect { authenticator.send(:fetch_access_token) }.to raise_error(RuntimeError, /FreshID token error/)
    end

    it 'returns access token from successful response' do
      credentials = double('Credentials', access_token: 'valid_token_abc')
      auth_response = double('AuthResponse', credentials: credentials, is_error: false)
      allow(::Freshworks::Auth).to receive(:refresh_client_access_token).and_return(auth_response)

      authenticator = described_class.new(nil)
      token = authenticator.send(:fetch_access_token)
      expect(token).to eq('valid_token_abc')
    end

    it 'returns nil when credentials are nil' do
      auth_response = double('AuthResponse', credentials: nil, is_error: false)
      allow(::Freshworks::Auth).to receive(:refresh_client_access_token).and_return(auth_response)

      authenticator = described_class.new(nil)
      token = authenticator.send(:fetch_access_token)
      expect(token).to be_nil
    end
  end
end

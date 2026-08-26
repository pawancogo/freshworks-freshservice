# frozen_string_literal: true

require_relative '../../spec_helper'

class DummyController
  include Ams::AgentStudioJwtConcern

  attr_accessor :account

  def initialize(account, current_user)
    @account = account
    @current_user = current_user
  end
end

RSpec.describe Ams::AgentStudioJwtConcern, type: :concern do
  include ActiveSupport::Testing::TimeHelpers

  let(:organisation) { double('Organisation', id: 'org-456') }
  let(:freshid_authorization) { double('FreshidAuthorization', uid: 'fid-789') }
  let(:account) { double('Account', id: 123, full_domain: 'test.freshservice.com', organisation: organisation) }
  let(:current_user) do
    double('User',
           id: 42,
           email: 'agent@example.com',
           name: 'Test Agent',
           privileges: 31,
           freshid_authorization: freshid_authorization,
           system_user?: false,
           agent?: true,
           is_account_admin?: false,
           play_god_admin?: false)
  end
  let(:controller) { DummyController.new(account, current_user) }
  let(:private_key_content) { OpenSSL::PKey::RSA.new(2048).to_pem }
  let(:private_key_path) { 'config/cert/ai_agents_private.pem' }

  before do
    allow(File).to receive(:read).and_call_original
    allow(File).to receive(:read).with(private_key_path).and_return(private_key_content)
    allow(File).to receive(:read).with(Rails.root.join(private_key_path).to_s).and_return(private_key_content)
  end

  describe '#jwt_payload' do
    it 'returns payload with correct structure' do
      payload = controller.send(:jwt_payload)
      expect(payload).to include(
        iss: 'freshservice',
        product: 'freshservice',
        account_id: '123',
        account_domain: 'test.freshservice.com',
        org_id: 'org-456',
        privileges: (2**262).to_s,
        type: 'agent',
        role: 'agent',
        user_id: '42',
        user_email: 'agent@example.com',
        username: 'Test Agent',
        org_user_id: 'fid-789'
      )
    end

    it 'includes current timestamp for iat' do
      frozen_time = Time.current
      travel_to(frozen_time) do
        payload = controller.send(:jwt_payload)
        expect(payload[:iat]).to eq(frozen_time.to_i)
      end
    end

    it 'includes expiry time 1 hour from now' do
      frozen_time = Time.current
      travel_to(frozen_time) do
        payload = controller.send(:jwt_payload)
        expect(payload[:exp]).to eq((frozen_time + 1.hour).to_i)
      end
    end

    context 'when organisation is nil' do
      let(:account) { double('Account', id: 123, full_domain: 'test.freshservice.com', organisation: nil) }

      it 'returns empty string for org_id' do
        payload = controller.send(:jwt_payload)
        expect(payload[:org_id]).to eq('')
      end
    end

    context 'when freshid_authorization is nil' do
      let(:current_user) do
        double('User', id: 42, email: 'agent@example.com', name: 'Test Agent',
               privileges: 31, freshid_authorization: nil,
               system_user?: false, agent?: true, is_account_admin?: false, play_god_admin?: false)
      end

      it 'returns empty string for org_user_id' do
        payload = controller.send(:jwt_payload)
        expect(payload[:org_user_id]).to eq('')
      end
    end

    context 'when user is a system user' do
      let(:current_user) do
        double('User', id: 1, email: 'system@freshservice.com', name: 'System',
               privileges: 0, freshid_authorization: freshid_authorization,
               system_user?: true, agent?: false, is_account_admin?: true, play_god_admin?: false)
      end

      it 'returns system type and account_admin role' do
        payload = controller.send(:jwt_payload)
        expect(payload[:type]).to eq('system')
        expect(payload[:role]).to eq('account_admin')
        expect(payload[:privileges]).to eq((2**262).to_s)
      end
    end

    context 'when user is a requester' do
      let(:current_user) do
        double('User', id: 99, email: 'requester@example.com', name: 'Requester',
               privileges: 0, freshid_authorization: freshid_authorization,
               system_user?: false, agent?: false, is_account_admin?: false, play_god_admin?: false)
      end

      it 'returns requester type and requester role' do
        payload = controller.send(:jwt_payload)
        expect(payload[:type]).to eq('requester')
        expect(payload[:role]).to eq('requester')
      end
    end

    context 'when user is a play_god_admin' do
      let(:current_user) do
        double('User', id: 42, email: 'admin@example.com', name: 'Admin',
               privileges: 31, freshid_authorization: freshid_authorization,
               system_user?: false, agent?: true, is_account_admin?: false, play_god_admin?: true)
      end

      it 'returns play_god_admin role' do
        payload = controller.send(:jwt_payload)
        expect(payload[:role]).to eq('play_god_admin')
      end
    end
  end

  describe '#jwt_headers' do
    it 'returns headers with correct structure' do
      headers = controller.send(:jwt_headers)
      expect(headers).to eq(
        typ: 'JWT',
        alg: 'RS256',
        kid: 'freshservice_v1'
      )
    end
  end

  describe '#private_key' do
    it 'reads and caches the private key' do
      expect(File).to receive(:read).with(private_key_path).once.and_return(private_key_content)
      key1 = controller.send(:private_key)
      key2 = controller.send(:private_key)
      expect(key1).to be_a(OpenSSL::PKey::RSA)
      expect(key2).to equal(key1)
    end
  end

  describe '#generate_jwt_token' do
    it 'encodes payload with private key using RS256 algorithm' do
      token = controller.send(:generate_jwt_token)
      private_key = controller.send(:private_key)
      decoded = JWT.decode(token, private_key.public_key, true, { algorithm: 'RS256' })
      payload = decoded.first
      expect(payload['product']).to eq('freshservice')
      expect(payload['account_id']).to eq('123')
      expect(payload['username']).to eq('Test Agent')
    end
  end

  describe 'constants' do
    it 'defines PRODUCT as freshservice' do
      expect(Ams::AgentStudioJwtConcern::PRODUCT).to eq('freshservice')
    end

    it 'defines JWT_EXPIRY_TIME as 1 hour' do
      expect(Ams::AgentStudioJwtConcern::JWT_EXPIRY_TIME).to eq(1.hour)
    end

    it 'defines ALGORITHM as RS256' do
      expect(Ams::AgentStudioJwtConcern::ALGORITHM).to eq('RS256')
    end
  end

  describe '#headers' do
    it 'returns the standard A3 request headers' do
      token = 'mock-jwt-token'
      allow(controller).to receive(:generate_jwt_token).and_return(token)

      expect(controller.send(:headers)).to eq(
        'Authorization' => "Bearer #{token}",
        'x-fwi-tenant-account-id' => account.id.to_s,
        'x-fwi-tenant-id' => 'freshservice',
        'Content-Type' => 'application/json'
      )
    end
  end
end

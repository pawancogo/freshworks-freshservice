# frozen_string_literal: true
require 'rails_helper'

RSpec.describe InstanceService, type: :model do

  let(:instance_service) { FactoryBot.create(:instance_service, primary_token: 'encrypted_primary_token', secondary_token: 'encrypted_secondary_token') }

  describe '#promote_secondary_token' do
    it 'promotes the secondary token to primary token' do
      instance_service.promote_secondary_token
      expect(instance_service.primary_token).to eq('encrypted_secondary_token')
      expect(instance_service.secondary_token).to be_nil
    end

    it 'raises an error if secondary token is not present' do
      instance_service.update(secondary_token: nil)
      expect { instance_service.promote_secondary_token }.to raise_error('Secondary token is not present')
    end
  end

  describe '#decrypted_primary_token' do
    it 'returns the decrypted primary token' do
      allow(instance_service).to receive(:decrypt_token).with('encrypted_primary_token').and_return('decrypted_primary_token')
      expect(instance_service.decrypted_primary_token).to eq('decrypted_primary_token')
    end
  end

  describe '#decrypted_secondary_token' do
    it 'returns the decrypted secondary token' do
      allow(instance_service).to receive(:decrypt_token).with('encrypted_secondary_token').and_return('decrypted_secondary_token')
      expect(instance_service.decrypted_secondary_token).to eq('decrypted_secondary_token')
    end

    it 'decrypted_secondary_token to be nil if there is no seconday token generated' do
      @instance_service = FactoryBot.create(:instance_service, primary_token: 'encrypted_primary_token')
      expect(@instance_service.decrypted_secondary_token).to be_nil
    end
  end

  describe '#valid_token?' do
    let(:instance_service) { FactoryBot.create(:instance_service, primary_token: 'encrypted_primary_token', secondary_token: 'encrypted_secondary_token') }

    context 'when primary token matches' do
      before do
        allow(instance_service).to receive(:decrypted_primary_token).and_return('decrypted_primary_token')
      end

      it 'returns true for a valid primary token' do
        expect(instance_service.valid_token?('decrypted_primary_token')).to be true
      end

      it 'returns false for a different token when primary token matches' do
        expect(instance_service.valid_token?('different_token')).to be false
      end
    end

    context 'when primary token does not match but secondary token matches' do
      before do
        allow(instance_service).to receive(:decrypted_primary_token).and_return('decrypted_primary_token')
        allow(instance_service).to receive(:decrypted_secondary_token).and_return('decrypted_secondary_token')
      end

      it 'returns true for a valid secondary token' do
        expect(instance_service.valid_token?('decrypted_secondary_token')).to be true
      end

      it 'returns false for a different token when secondary token matches' do
        expect(instance_service.valid_token?('different_token')).to be false
      end
    end

    context 'when neither primary nor secondary token matches' do
      before do
        allow(instance_service).to receive(:decrypted_primary_token).and_return('decrypted_primary_token')
        allow(instance_service).to receive(:decrypted_secondary_token).and_return('decrypted_secondary_token')
      end

      it 'returns false for an invalid token' do
        expect(instance_service.valid_token?('invalid_token')).to be false
      end

      it 'returns false for nil token' do
        expect(instance_service.valid_token?(nil)).to be false
      end

      it 'returns false for empty string token' do
        expect(instance_service.valid_token?('')).to be false
      end
    end

    context 'when secondary token is not present' do
      let(:instance_service_without_secondary) { FactoryBot.create(:instance_service, primary_token: 'encrypted_primary_token', secondary_token: nil) }

      before do
        allow(instance_service_without_secondary).to receive(:decrypted_primary_token).and_return('decrypted_primary_token')
        allow(instance_service_without_secondary).to receive(:decrypted_secondary_token).and_return(nil)
      end

      it 'returns true for valid primary token' do
        expect(instance_service_without_secondary.valid_token?('decrypted_primary_token')).to be true
      end

      it 'returns false for any other token' do
        expect(instance_service_without_secondary.valid_token?('any_other_token')).to be false
      end

      it 'returns false for secondary token value when secondary token is nil' do
        expect(instance_service_without_secondary.valid_token?('decrypted_secondary_token')).to be false
      end
    end

    context 'when decrypted_primary_token raises an error' do
      before do
        allow(instance_service).to receive(:decrypted_primary_token).and_raise(StandardError.new('Decryption error'))
        allow(instance_service).to receive(:decrypted_secondary_token).and_return('decrypted_secondary_token')
      end

      it 'logs the error and returns false' do
        expect(Rails.logger).to receive(:error).with(/Error validating token: Decryption error/)
        expect(instance_service.valid_token?('any_token')).to be false
      end

      it 'includes backtrace in error log' do
        expect(Rails.logger).to receive(:error).with(/Error validating token: Decryption error :: .*/)
        instance_service.valid_token?('any_token')
      end
    end

    context 'when decrypted_secondary_token raises an error' do
      before do
        allow(instance_service).to receive(:decrypted_primary_token).and_return('decrypted_primary_token')
        allow(instance_service).to receive(:decrypted_secondary_token).and_raise(StandardError.new('Secondary decryption error'))
      end

      it 'logs the error and returns false' do
        expect(Rails.logger).to receive(:error).with(/Error validating token: Secondary decryption error/)
        expect(instance_service.valid_token?('decrypted_secondary_token')).to be false
      end
    end

    context 'when both decrypted tokens raise errors' do
      before do
        allow(instance_service).to receive(:decrypted_primary_token).and_raise(StandardError.new('Primary decryption error'))
        allow(instance_service).to receive(:decrypted_secondary_token).and_raise(StandardError.new('Secondary decryption error'))
      end

      it 'logs the error and returns false' do
        expect(Rails.logger).to receive(:error).with(/Error validating token: Primary decryption error/)
        expect(instance_service.valid_token?('any_token')).to be false
      end
    end

    context 'with different token formats' do
      before do
        allow(instance_service).to receive(:decrypted_primary_token).and_return('decrypted_primary_token')
        allow(instance_service).to receive(:decrypted_secondary_token).and_return('decrypted_secondary_token')
      end

      it 'handles string tokens correctly' do
        expect(instance_service.valid_token?('decrypted_primary_token')).to be true
        expect(instance_service.valid_token?('decrypted_secondary_token')).to be true
      end

      it 'handles numeric tokens correctly' do
        allow(instance_service).to receive(:decrypted_primary_token).and_return('12345')
        expect(instance_service.valid_token?('12345')).to be true
        expect(instance_service.valid_token?(12345)).to be false
      end

      it 'handles special characters in tokens' do
        special_token = 'token@#$%^&*()_+-=[]{}|;:,.<>?'
        allow(instance_service).to receive(:decrypted_primary_token).and_return(special_token)
        expect(instance_service.valid_token?(special_token)).to be true
      end

      it 'handles very long tokens' do
        long_token = 'a' * 1000
        allow(instance_service).to receive(:decrypted_primary_token).and_return(long_token)
        expect(instance_service.valid_token?(long_token)).to be true
      end
    end

    context 'with case sensitivity' do
      before do
        allow(instance_service).to receive(:decrypted_primary_token).and_return('Token123')
        allow(instance_service).to receive(:decrypted_secondary_token).and_return('token123')
      end

      it 'is case sensitive' do
        expect(instance_service.valid_token?('Token123')).to be true
        expect(instance_service.valid_token?('token123')).to be true
        expect(instance_service.valid_token?('TOKEN123')).to be false
        expect(instance_service.valid_token?('Token123')).to be true
      end
    end

    context 'when tokens are identical' do
      before do
        allow(instance_service).to receive(:decrypted_primary_token).and_return('same_token')
        allow(instance_service).to receive(:decrypted_secondary_token).and_return('same_token')
      end

      it 'returns true for the matching token' do
        expect(instance_service.valid_token?('same_token')).to be true
      end

      it 'returns false for non-matching tokens' do
        expect(instance_service.valid_token?('different_token')).to be false
      end
    end
  end

  describe '#make_api_request' do
    let(:request_params) { { key: 'value' } }
    let(:path_key) { 'some_path' }
    let(:path_params) { { id: 1 } }

    context 'when service is not verified' do
      it 'raises an error' do
        instance_service.update(verified: false)
        expect { instance_service.safe_send(:make_api_request, request_params, path_key, path_params) }.to raise_error("#{instance_service.name} Service not verified")
      end
    end

    context 'when service is verified' do
      before do
        instance_service.update(verified: true)
      end

      context 'when service name matches sandbox core service name' do
        before do
          allow(Rails.configuration.sandbox_core).to receive(:[]).with(:service_name).and_return(instance_service.name)
        end

        it 'calls invoke_internal_request with request_params and path_key' do
          expect(InstanceServiceApiClient).to receive(:invoke_internal_request).with(request_params, path_key)
          instance_service.safe_send(:make_api_request, request_params, path_key, path_params)
        end

        it 'does not call invoke_api_request' do
          allow(InstanceServiceApiClient).to receive(:invoke_internal_request)
          expect(InstanceServiceApiClient).not_to receive(:invoke_api_request)
          instance_service.safe_send(:make_api_request, request_params, path_key, path_params)
        end
      end

      context 'when service name does not match sandbox core service name' do
        before do
          allow(Rails.configuration.sandbox_core).to receive(:[]).with(:service_name).and_return('different_service')
        end

        it 'calls invoke_api_request with self as first parameter and all other parameters' do
          expect(InstanceServiceApiClient).to receive(:invoke_api_request).with(instance_service, request_params, path_key, path_params)
          instance_service.safe_send(:make_api_request, request_params, path_key, path_params)
        end

        it 'calls invoke_api_request without path_params when not provided' do
          expect(InstanceServiceApiClient).to receive(:invoke_api_request).with(instance_service, request_params, path_key, nil)
          instance_service.safe_send(:make_api_request, request_params, path_key)
        end

        it 'does not call invoke_internal_request' do
          allow(InstanceServiceApiClient).to receive(:invoke_api_request)
          expect(InstanceServiceApiClient).not_to receive(:invoke_internal_request)
          instance_service.safe_send(:make_api_request, request_params, path_key, path_params)
        end
      end
    end
  end

  describe 'private methods' do
    it 'generate and decrypt token' do
      allow(SecureRandom).to receive(:hex).with(20).and_return('testToken1234')
      token = instance_service.safe_send(:generate_token)
      expect(token).to include('data', 'iv')
      expect(instance_service.safe_send(:decrypt_token, token)).to eq('testToken1234')
    end
    it 'generate primary token' do
      @instance_service = InstanceService.new(name: 'test_instance_service', host_url: 'test_instance_service.com/instance_management/sdk')
      allow(@instance_service).to receive(:generate_token).and_return('token')
      @instance_service.save!
      expect(@instance_service.primary_token).to eq('token')
    end
    it 'generate secondary token' do
      instance_service.update(secondary_token: nil)
      instance_service.safe_send(:generate_secondary_token)
      expect(instance_service.secondary_token).not_to be_nil
    end
    it 'check verified status' do
      instance_service.update(verified: true)
      instance_service.safe_send(:check_verified_status)
      expect(instance_service.errors).to be_empty
    end
    it 'check verified status' do
      instance_service.update(verified: false)
      instance_service.safe_send(:check_verified_status)
      expect(instance_service.errors[:verified]).to include('Cannot set verified status')
    end
    it 'encryption configuration' do
      expect(instance_service.safe_send(:encryption_algorithm)).to eq('AES-256-CBC')
      expect(instance_service.safe_send(:encryption_secret_key).length).to eq(32)
    end
  end
end

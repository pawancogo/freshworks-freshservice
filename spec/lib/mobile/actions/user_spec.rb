# frozen_string_literal: true
require 'spec_helper'

RSpec.describe Mobile::Actions::User, type: :module do
  include AccountHelper
  include UsersHelper

  let(:user) { @account.users.first }
  let(:mobile_token_key) { MobileConfig['mobile_token_key'] }
  let(:persistent_token) { SecureRandom.hex(32) }

  before(:each) do
    @account.make_current
  end

  describe '#generate_mobile_access_token_v2' do
    context 'HMAC format and stability' do
      before do
        user.update_column(:mobile_persistent_token, persistent_token)
      end

      it 'returns a valid HMAC SHA512 hex digest' do
        token = user.send(:generate_mobile_access_token_v2, persistent_token)

        aggregate_failures do
          expect(token).to be_present
          expect(token).to be_a(String)
          expect(token.length).to eq(128) # SHA512 hex digest is always 128 characters
          expect(token).to match(/\A[a-f0-9]{128}\z/) # Valid hex format
        end
      end

      it 'produces stable output for the same inputs' do
        token1 = user.send(:generate_mobile_access_token_v2, persistent_token)
        token2 = user.send(:generate_mobile_access_token_v2, persistent_token)

        expect(token1).to eq(token2)
      end

      it 'uses both mobile_persistent_token and crypted_password in generation' do
        # Calculate expected token manually
        token_param = persistent_token.to_s + user.crypted_password.to_s
        expected_token = OpenSSL::HMAC.hexdigest('sha512', mobile_token_key, token_param)

        actual_token = user.send(:generate_mobile_access_token_v2, persistent_token)

        expect(actual_token).to eq(expected_token)
      end

      it 'generates different tokens for different persistent_token values' do
        token1_value = SecureRandom.hex(32)
        token2_value = SecureRandom.hex(32)

        token1 = user.send(:generate_mobile_access_token_v2, token1_value)
        token2 = user.send(:generate_mobile_access_token_v2, token2_value)

        expect(token1).not_to eq(token2)
      end
    end

    context 'password change invalidation' do
      before do
        user.update_column(:mobile_persistent_token, persistent_token)
        # Set initial password
        user.password = 'OriginalPassword123!'
        user.password_confirmation = 'OriginalPassword123!'
        user.save!
      end

      it 'produces different HMAC when crypted_password changes' do
        # Generate token with original password
        old_crypted_password = user.crypted_password
        old_token = user.send(:generate_mobile_access_token_v2, persistent_token)

        # Change password (this updates crypted_password via Authlogic)
        user.password = 'NewPassword456!'
        user.password_confirmation = 'NewPassword456!'
        user.save!
        user.reload

        new_crypted_password = user.crypted_password
        new_token = user.send(:generate_mobile_access_token_v2, persistent_token)

        aggregate_failures do
          expect(old_crypted_password).not_to eq(new_crypted_password)
          expect(old_token).not_to eq(new_token)
          expect(new_token).to match(/\A[a-f0-9]{128}\z/) # Still valid format
        end
      end

      it 'generates correct HMAC after password change' do
        # Change password
        user.password = 'NewPassword456!'
        user.password_confirmation = 'NewPassword456!'
        user.save!
        user.reload

        # Verify new token is correctly calculated
        new_token = user.send(:generate_mobile_access_token_v2, persistent_token)
        token_param = persistent_token.to_s + user.crypted_password.to_s
        expected_token = OpenSSL::HMAC.hexdigest('sha512', mobile_token_key, token_param)

        expect(new_token).to eq(expected_token)
      end

      it 'old token value cannot be reproduced after password change' do
        old_crypted_password = user.crypted_password
        old_token_param = persistent_token.to_s + old_crypted_password.to_s
        old_expected_token = OpenSSL::HMAC.hexdigest('sha512', mobile_token_key, old_token_param)

        # Change password
        user.password = 'NewPassword456!'
        user.password_confirmation = 'NewPassword456!'
        user.save!
        user.reload

        # Current token should not match old expected token
        current_token = user.send(:generate_mobile_access_token_v2, persistent_token)

        expect(current_token).not_to eq(old_expected_token)
      end
    end

    context 'edge cases' do
      it 'handles nil token_param gracefully' do
        user.update_column(:mobile_persistent_token, nil)

        token = user.send(:generate_mobile_access_token_v2, nil)

        # Should still generate valid token using just crypted_password
        token_param = '' + user.crypted_password.to_s
        expected_token = OpenSSL::HMAC.hexdigest('sha512', mobile_token_key, token_param)

        aggregate_failures do
          expect(token).to eq(expected_token)
          expect(token.length).to eq(128)
        end
      end

      it 'handles empty string token_param' do
        token = user.send(:generate_mobile_access_token_v2, '')

        token_param = '' + user.crypted_password.to_s
        expected_token = OpenSSL::HMAC.hexdigest('sha512', mobile_token_key, token_param)

        expect(token).to eq(expected_token)
      end
    end

    context 'comparison with different users' do
      let(:user2) { @account.users.last }

      before do
        user.update_column(:mobile_persistent_token, persistent_token)
        user2.update_column(:mobile_persistent_token, persistent_token)
      end

      it 'generates different tokens for different users with same persistent_token' do
        token1 = user.send(:generate_mobile_access_token_v2, persistent_token)
        token2 = user2.send(:generate_mobile_access_token_v2, persistent_token)

        # Different users have different crypted_passwords
        expect(token1).not_to eq(token2)
      end
    end
  end

  describe '#mobile_jwt_secret_v2' do
    before do
      user.update_column(:mobile_persistent_token, persistent_token)
    end

    it 'generates HMAC secret using generate_mobile_access_token_v2 output' do
      allow(user).to receive(:mobile_persistent_token).and_return(persistent_token)

      secret = user.mobile_jwt_secret_v2

      # Secret should be HMAC of the token_v2 output
      access_token_v2 = user.send(:generate_mobile_access_token_v2, persistent_token)
      expected_secret = OpenSSL::HMAC.hexdigest('sha512', mobile_token_key, access_token_v2.to_s)

      expect(secret).to eq(expected_secret)
    end

    it 'changes when password changes' do
      allow(user).to receive(:mobile_persistent_token).and_return(persistent_token)

      old_secret = user.mobile_jwt_secret_v2

      # Change password
      user.password = 'NewSecurePassword123!'
      user.password_confirmation = 'NewSecurePassword123!'
      user.save!
      user.reload

      new_secret = user.mobile_jwt_secret_v2

      expect(old_secret).not_to eq(new_secret)
    end
  end
end

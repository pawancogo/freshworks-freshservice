# frozen_string_literal: true
require_relative '../../../spec_helper'
require 'spec_helper'

module Itil
  RSpec.describe Itil::Credentials do

    before_all do
      account.itil_credentials.destroy_all
    end

    describe 'access_token' do
      context 'get access token for oauth credentials' do
        it 'returns access token from redis' do
          # ARRANGE
          token = 'ABC'
          credential_data = { 'credentials' => { 'client_id' => SecureRandom.hex(6), 'client_secret' => SecureRandom.hex(6), 'scope' => Faker::Lorem.words(number: 2).join(' '), 'grant_type' => ::Itil::CredentialsConstants::INVERTED_GRANT['auth_code'], 'req_type' => ::Itil::CredentialsConstants::REQUEST_TYPE.invert['request_header'] }, 'token' => { 'access_token' => token, 'refresh_token' => SecureRandom.hex(6) } }
          create_params = {
            name: Faker::Name.name,
            credential_type: 4,
            active: 1,
            credential_data: credential_data,
            oauth_token: { 'access_token' => token, 'refresh_token' => SecureRandom.hex(6), 'expires_in' => (Time.zone.now + 50.minutes).to_i }
          }
          credential = Account.current.itil_credentials.new(create_params)
          credential.save

          public_key = OpenSSL::PKey::RSA.new(File.read('config/cert/public.pem'))
          encrypted_access_token = JWE.encrypt(token, public_key)

          credential_key = Itil::RedisKeys::OAUTH2_CREDENTIAL % { account_id: Account.current.id, obj_id: credential.id }
          refresh_key = Itil::RedisKeys::OAUTH2_REFRESH_REQUIRED % { account_id: Account.current.id }

          allow(BaseRedis).to receive(:get_key).with(credential_key).and_return(encrypted_access_token)
          allow(BaseRedis).to receive(:get_key).with(refresh_key).and_return(nil)
          allow(BaseRedis).to receive(:get_expiry).with(credential_key).and_return(3000)

          # ACT
          access_token = credential.access_token
          # ASSERT
          expect(access_token).to eq(token)
        end

        it 'refreshes token when refresh_required flag is present' do
          token = 'ABC'
          oauth_response_token = { access_token: 'REFRESHED_TOKEN', refresh_token: 'NEW_REFRESH', expires_at: (Time.zone.now + 60.minutes).to_i }
          credential_data = { 'credentials' => { 'client_id' => SecureRandom.hex(6), 'client_secret' => SecureRandom.hex(6), 'scope' => Faker::Lorem.words(number: 2).join(' '), 'grant_type' => ::Itil::CredentialsConstants::INVERTED_GRANT['auth_code'], 'req_type' => ::Itil::CredentialsConstants::REQUEST_TYPE.invert['request_header'] }, 'token' => { 'access_token' => token, 'refresh_token' => SecureRandom.hex(6) } }
          create_params = {
            name: Faker::Name.name,
            credential_type: 4,
            active: 1,
            credential_data: credential_data,
            oauth_token: { 'access_token' => token, 'refresh_token' => SecureRandom.hex(6), 'expires_in' => (Time.zone.now + 50.minutes).to_i }
          }
          credential = Account.current.itil_credentials.new(create_params)
          credential.save

          public_key = OpenSSL::PKey::RSA.new(File.read('config/cert/public.pem'))
          encrypted_access_token = JWE.encrypt(token, public_key)

          credential_key = Itil::RedisKeys::OAUTH2_CREDENTIAL % { account_id: Account.current.id, obj_id: credential.id }
          refresh_key = Itil::RedisKeys::OAUTH2_REFRESH_REQUIRED % { account_id: Account.current.id }

          allow(BaseRedis).to receive(:get_key).with(credential_key).and_return(encrypted_access_token)
          allow(BaseRedis).to receive(:get_key).with(refresh_key).and_return('true')

          oauth2_client = double(OAuth2::Client)
          oauth_helper = double(OauthHelper)
          allow(OauthHelper).to receive(:new).and_return(oauth_helper)
          allow(oauth_helper).to receive(:oauth2_client).and_return(oauth2_client)
          oauth2_access_token = double(OAuth2::AccessToken)
          allow(OAuth2::AccessToken).to receive(:from_hash).with(anything, anything).and_return(oauth2_access_token)
          allow(oauth2_access_token).to receive(:refresh!).and_return(oauth_response_token)

          access_token_received = credential.access_token

          expect(access_token_received).to eq('REFRESHED_TOKEN')
        end

        it 'logs cache hit when token is retrieved from redis' do
          token = 'ABC'
          credential_data = { 'credentials' => { 'client_id' => SecureRandom.hex(6), 'client_secret' => SecureRandom.hex(6), 'scope' => Faker::Lorem.words(number: 2).join(' '), 'grant_type' => ::Itil::CredentialsConstants::INVERTED_GRANT['auth_code'], 'req_type' => ::Itil::CredentialsConstants::REQUEST_TYPE.invert['request_header'] }, 'token' => { 'access_token' => token, 'refresh_token' => SecureRandom.hex(6) } }
          create_params = {
            name: Faker::Name.name,
            credential_type: 4,
            active: 1,
            credential_data: credential_data,
            oauth_token: { 'access_token' => token, 'refresh_token' => SecureRandom.hex(6), 'expires_in' => (Time.zone.now + 50.minutes).to_i }
          }
          credential = Account.current.itil_credentials.new(create_params)
          credential.save

          public_key = OpenSSL::PKey::RSA.new(File.read('config/cert/public.pem'))
          encrypted_access_token = JWE.encrypt(token, public_key)

          credential_key = Itil::RedisKeys::OAUTH2_CREDENTIAL % { account_id: Account.current.id, obj_id: credential.id }
          refresh_key = Itil::RedisKeys::OAUTH2_REFRESH_REQUIRED % { account_id: Account.current.id }

          allow(BaseRedis).to receive(:get_key).with(credential_key).and_return(encrypted_access_token)
          allow(BaseRedis).to receive(:get_key).with(refresh_key).and_return(nil)
          allow(BaseRedis).to receive(:get_expiry).with(credential_key).and_return(1800)
          allow(Rails.logger).to receive(:info)

          credential.access_token

          expect(Rails.logger).to have_received(:info).with(/OAuth2 token cache hit.*credential_id: #{credential.id}.*ttl: 1800s/)
        end

        it 'logs cache miss when token needs refresh' do
          token = 'ABC'
          oauth_response_token = { access_token: 'NEW_TOKEN', refresh_token: 'NEW_REFRESH', expires_at: (Time.zone.now + 60.minutes).to_i }
          credential_data = { 'credentials' => { 'client_id' => SecureRandom.hex(6), 'client_secret' => SecureRandom.hex(6), 'scope' => Faker::Lorem.words(number: 2).join(' '), 'grant_type' => ::Itil::CredentialsConstants::INVERTED_GRANT['auth_code'], 'req_type' => ::Itil::CredentialsConstants::REQUEST_TYPE.invert['request_header'] }, 'token' => { 'access_token' => token, 'refresh_token' => SecureRandom.hex(6) } }
          create_params = {
            name: Faker::Name.name,
            credential_type: 4,
            active: 1,
            credential_data: credential_data,
            oauth_token: { 'access_token' => token, 'refresh_token' => SecureRandom.hex(6), 'expires_in' => (Time.zone.now + 50.minutes).to_i }
          }
          credential = Account.current.itil_credentials.new(create_params)
          credential.save

          credential_key = Itil::RedisKeys::OAUTH2_CREDENTIAL % { account_id: Account.current.id, obj_id: credential.id }
          refresh_key = Itil::RedisKeys::OAUTH2_REFRESH_REQUIRED % { account_id: Account.current.id }

          allow(BaseRedis).to receive(:get_key).with(credential_key).and_return(nil)
          allow(BaseRedis).to receive(:get_key).with(refresh_key).and_return(nil)
          allow(Rails.logger).to receive(:info)

          oauth2_client = double(OAuth2::Client)
          oauth_helper = double(OauthHelper)
          allow(OauthHelper).to receive(:new).and_return(oauth_helper)
          allow(oauth_helper).to receive(:oauth2_client).and_return(oauth2_client)
          oauth2_access_token = double(OAuth2::AccessToken)
          allow(OAuth2::AccessToken).to receive(:from_hash).with(anything, anything).and_return(oauth2_access_token)
          allow(oauth2_access_token).to receive(:refresh!).and_return(oauth_response_token)

          credential.access_token

          expect(Rails.logger).to have_received(:info).with(/OAuth2 token cache miss.*credential_id: #{credential.id}/)
        end

        it 'returns access token from oauth server and updates refresh token to db' do
          # ARRANGE
          access_token = 'ABC'
          oauth_response_token = { access_token: 'BCD', refresh_token: 'CDE', expires_at: 1730867771, expires_in: 3600 }
          credential_data = { 'credentials' => { 'client_id' => SecureRandom.hex(6), 'client_secret' => SecureRandom.hex(6), 'scope' => Faker::Lorem.words(number: 2).join(' '), 'grant_type' => ::Itil::CredentialsConstants::INVERTED_GRANT['auth_code'], 'req_type' => ::Itil::CredentialsConstants::REQUEST_TYPE.invert['request_header'] }, 'token' => { 'access_token' => access_token, 'refresh_token' => SecureRandom.hex(6) } }
          create_params = {
            name: Faker::Name.name,
            credential_type: 4,
            active: 1,
            credential_data: credential_data,
            oauth_token: { 'access_token' => access_token, 'refresh_token' => SecureRandom.hex(6), 'expires_in' => (Time.zone.now + 50.minutes).to_i }
          }
          credential = Account.current.itil_credentials.new(create_params)
          credential.save
          credential
          oauth2_client = double(OAuth2::Client)
          oauth_helper = double(OauthHelper)
          allow(OauthHelper).to receive(:new).and_return(oauth_helper)
          allow(oauth_helper).to receive(:oauth2_client).and_return(oauth2_client)
          oauth2_access_token = double(OAuth2::AccessToken)
          allow(OAuth2::AccessToken).to receive(:from_hash).with(anything, anything).and_return(oauth2_access_token)
          allow(BaseRedis)
            .to receive(:get_key)
                  .and_return(nil)
          allow(oauth2_access_token)
            .to receive(:refresh!)
                  .and_return(oauth_response_token)

          # ACT
          access_token_received = credential.access_token

          # ASSERT
          expect(access_token_received).to eq('BCD')
          expect(credential.reload.credential_data_decrypted['token']['refresh_token']).to eq('CDE')
        end
        it 'returns access token from oauth server without expires key and updates refresh token to db' do
          # ARRANGE
          access_token = 'ABC'
          oauth_response_token = { access_token: 'BCD', refresh_token: 'CDE'}
          credential_data = { 'credentials' => { 'client_id' => SecureRandom.hex(6), 'client_secret' => SecureRandom.hex(6), 'scope' => Faker::Lorem.words(number: 2).join(' '), 'grant_type' => ::Itil::CredentialsConstants::INVERTED_GRANT['auth_code'], 'req_type' => ::Itil::CredentialsConstants::REQUEST_TYPE.invert['request_header'] }, 'token' => { 'access_token' => access_token, 'refresh_token' => SecureRandom.hex(6) } }
          create_params = {
            name: Faker::Name.name,
            credential_type: 4,
            active: 1,
            credential_data: credential_data,
            oauth_token: { 'access_token' => access_token, 'refresh_token' => SecureRandom.hex(6), 'expires_in' => (Time.zone.now + 50.minutes).to_i }
          }
          credential = Account.current.itil_credentials.new(create_params)
          credential.save
          credential
          oauth2_client = double(OAuth2::Client)
          oauth_helper = double(OauthHelper)
          allow(OauthHelper).to receive(:new).and_return(oauth_helper)
          allow(oauth_helper).to receive(:oauth2_client).and_return(oauth2_client)
          oauth2_access_token = double(OAuth2::AccessToken)
          allow(OAuth2::AccessToken).to receive(:from_hash).with(anything, anything).and_return(oauth2_access_token)
          allow(BaseRedis)
            .to receive(:get_key)
                  .and_return(nil)
          allow(oauth2_access_token)
            .to receive(:refresh!)
                  .and_return(oauth_response_token)

          # ACT
          access_token_received = credential.access_token

          # ASSERT
          expect(access_token_received).to eq('BCD')
          expect(credential.reload.credential_data_decrypted['token']['refresh_token']).to eq('CDE')
        end
        it 'returns access token when oauth server throws error' do
          # ARRANGE
          access_token = 'ABC'
          credential_data = { 'credentials' => { 'client_id' => SecureRandom.hex(6), 'client_secret' => SecureRandom.hex(6), 'scope' => Faker::Lorem.words(number: 2).join(' '), 'grant_type' => ::Itil::CredentialsConstants::INVERTED_GRANT['auth_code'], 'req_type' => ::Itil::CredentialsConstants::REQUEST_TYPE.invert['request_header'] }, 'token' => { 'access_token' => access_token, 'refresh_token' => SecureRandom.hex(6) } }
          create_params = {
            name: Faker::Name.name,
            credential_type: 4,
            active: 1,
            credential_data: credential_data,
            oauth_token: { 'access_token' => access_token, 'refresh_token' => SecureRandom.hex(6), 'expires_in' => (Time.zone.now + 50.minutes).to_i }
          }
          credential = Account.current.itil_credentials.new(create_params)
          credential.save
          credential
          oauth2_client = double(OAuth2::Client)
          oauth_helper = double(OauthHelper)
          allow(OauthHelper).to receive(:new).and_return(oauth_helper)
          allow(oauth_helper).to receive(:oauth2_client).and_return(oauth2_client)
          oauth2_access_token = double(OAuth2::AccessToken)
          allow(OAuth2::AccessToken).to receive(:from_hash).with(anything, anything).and_return(oauth2_access_token)
          allow(BaseRedis)
            .to receive(:get_key)
                  .and_return(nil)
          allow(oauth2_access_token)
            .to receive(:refresh!)
                  .and_raise(StandardError.new('OAUTH Exception'))

          # ACT
          credential.access_token

          # ASSERT
          begin
            expect(credential.access_token).not_to raise_error
          rescue RSpec::Expectations::ExpectationNotMetError => e
            expect(e.message).not_to include 'OAUTH Exception'
          end
        end

        it 'returns access token from oauth server for grant credential' do
          access_token = 'ABC'
          credential_data = { 'credentials' => { 'client_id' => SecureRandom.hex(6), 'client_secret' => SecureRandom.hex(6), 'scope' => Faker::Lorem.words(number: 2).join(' '), 'grant_type' => ::Itil::CredentialsConstants::INVERTED_GRANT['client_credential'], 'req_type' => ::Itil::CredentialsConstants::REQUEST_TYPE.invert['request_header'] }, 'token' => { 'access_token' => access_token, 'refresh_token' => SecureRandom.hex(6) } }
          create_params = {
            name: Faker::Name.name,
            credential_type: 4,
            active: 1,
            credential_data: credential_data,
            oauth_token: { 'access_token' => access_token, 'refresh_token' => SecureRandom.hex(6), 'expires_in' => (Time.zone.now + 50.minutes).to_i }
          }

          credential = Account.current.itil_credentials.new(create_params)
          credential.save
          credential
          oauth2_client = double(OAuth2::Client)
          oauth_helper = double(OauthHelper)
          allow(OauthHelper).to receive(:new).and_return(oauth_helper)
          allow(oauth_helper).to receive(:oauth2_client).and_return(oauth2_client)
          allow(BaseRedis)
            .to receive(:get_key)
                  .and_return(nil)
          allow(oauth_helper)
            .to receive(:grant_client_credential)
                  .and_return({data: {}})

          # ACT
          access_token_received = credential.access_token

          # ASSERT
          expect(access_token_received).to be_nil
        end

        it 'replaces /token with /refresh for Adobe Sign token_url during refresh' do
          # ARRANGE
          token_url = 'https://api.na4.adobesign.com/oauth/v2/token'
          updated_token_url = 'https://api.na4.adobesign.com/oauth/v2/refresh'
          access_token = 'ABC'
          oauth_response_token = { access_token: 'UPDATED_TOKEN', refresh_token: 'UPDATED_REFRESH', expires_at: (Time.zone.now + 60.minutes).to_i }

          credential_data = {
            'credentials' => {
              'client_id' => SecureRandom.hex(6),
              'client_secret' => SecureRandom.hex(6),
              'scope' => Faker::Lorem.words(number: 2).join(' '),
              'grant_type' => ::Itil::CredentialsConstants::INVERTED_GRANT['auth_code'],
              'req_type' => ::Itil::CredentialsConstants::REQUEST_TYPE.invert['request_header'],
              'token_url' => token_url
            },
            'token' => {
              'access_token' => access_token,
              'refresh_token' => SecureRandom.hex(6)
            }
          }

          create_params = {
            name: Faker::Name.name,
            credential_type: ::Itil::CredentialsConstants::INVERT_TYPES['OAuth 2.0'],
            active: 1,
            credential_data: credential_data,
            oauth_token: {
              'access_token' => access_token,
              'refresh_token' => SecureRandom.hex(6),
              'expires_in' => (Time.zone.now + 50.minutes).to_i
            }
          }

          credential = Account.current.itil_credentials.new(create_params)
          credential.save

          oauth2_client = double(OAuth2::Client)
          oauth_helper = instance_double(OauthHelper)
          oauth2_access_token = double(OAuth2::AccessToken)

          allow(BaseRedis).to receive(:get_key).and_return(nil)

          allow(OauthHelper).to receive(:new).with(hash_including(token_url: updated_token_url), anything).and_return(oauth_helper)
          allow(oauth_helper).to receive(:oauth2_client).and_return(oauth2_client)
          allow(OAuth2::AccessToken).to receive(:from_hash).and_return(oauth2_access_token)
          allow(oauth2_access_token).to receive(:refresh!).and_return(oauth_response_token)

          # ACT
          returned_token = credential.access_token

          # ASSERT
          expect(returned_token).to eq('UPDATED_TOKEN')
          expect(OauthHelper).to have_received(:new).with(hash_including(token_url: updated_token_url), anything)
          expect(credential.reload.credential_data_decrypted['token']['refresh_token']).to eq('UPDATED_REFRESH')
        end
        it 'does not modify token_url if it is not an Adobe Sign URL' do
          # ARRANGE
          token_url = 'https://example.com/oauth/token'
          access_token = 'XYZ'
          oauth_response_token = { access_token: 'NEW_TOKEN', refresh_token: 'NEW_REFRESH', expires_at: (Time.zone.now + 60.minutes).to_i }

          credential_data = {
            'credentials' => {
              'client_id' => SecureRandom.hex(6),
              'client_secret' => SecureRandom.hex(6),
              'scope' => Faker::Lorem.words(number: 2).join(' '),
              'grant_type' => ::Itil::CredentialsConstants::INVERTED_GRANT['auth_code'],
              'req_type' => ::Itil::CredentialsConstants::REQUEST_TYPE.invert['request_header'],
              'token_url' => token_url
            },
            'token' => {
              'access_token' => access_token,
              'refresh_token' => SecureRandom.hex(6)
            }
          }

          create_params = {
            name: Faker::Name.name,
            credential_type: ::Itil::CredentialsConstants::INVERT_TYPES['OAuth 2.0'],
            active: 1,
            credential_data: credential_data,
            oauth_token: {
              'access_token' => access_token,
              'refresh_token' => SecureRandom.hex(6),
              'expires_in' => (Time.zone.now + 50.minutes).to_i
            }
          }

          credential = Account.current.itil_credentials.new(create_params)
          credential.save

          oauth2_client = double(OAuth2::Client)
          oauth_helper = instance_double(OauthHelper)
          oauth2_access_token = double(OAuth2::AccessToken)

          allow(BaseRedis).to receive(:get_key).and_return(nil)
          allow(OauthHelper).to receive(:new).with(hash_including(token_url: token_url), anything).and_return(oauth_helper)
          allow(oauth_helper).to receive(:oauth2_client).and_return(oauth2_client)
          allow(OAuth2::AccessToken).to receive(:from_hash).and_return(oauth2_access_token)
          allow(oauth2_access_token).to receive(:refresh!).and_return(oauth_response_token)

          # ACT
          returned_token = credential.access_token

          # ASSERT
          expect(returned_token).to eq('NEW_TOKEN')
          expect(OauthHelper).to have_received(:new).with(hash_including(token_url: token_url), anything)
          expect(credential.reload.credential_data_decrypted['token']['refresh_token']).to eq('NEW_REFRESH')
        end
      end

      it 'logs and notices error when Adobe Sign refresh raises and observability is enabled' do
        # ARRANGE
        token_url = 'https://api.na4.adobesign.com/oauth/v2/token'
        updated_token_url = 'https://api.na4.adobesign.com/oauth/v2/refresh'
        access_token = 'ABC'
        credential_data = {
          'credentials' => {
            'client_id' => SecureRandom.hex(6),
            'client_secret' => SecureRandom.hex(6),
            'scope' => Faker::Lorem.words(number: 2).join(' '),
            'grant_type' => ::Itil::CredentialsConstants::INVERTED_GRANT['auth_code'],
            'req_type' => ::Itil::CredentialsConstants::REQUEST_TYPE.invert['request_header'],
            'token_url' => token_url
          },
          'token' => {
            'access_token' => access_token,
            'refresh_token' => SecureRandom.hex(6)
          }
        }

        create_params = {
          name: Faker::Name.name,
          credential_type: ::Itil::CredentialsConstants::INVERT_TYPES['OAuth 2.0'],
          active: 1,
          credential_data: credential_data,
          oauth_token: {
            'access_token' => access_token,
            'refresh_token' => SecureRandom.hex(6),
            'expires_in' => (Time.zone.now + 50.minutes).to_i
          }
        }

        credential = Account.current.itil_credentials.new(create_params)
        credential.save

        oauth2_client = double(OAuth2::Client)
        oauth_helper = instance_double(OauthHelper)
        oauth2_access_token = double(OAuth2::AccessToken)

        allow(BaseRedis).to receive(:get_key).and_return(nil)
        allow(OauthHelper).to receive(:new).with(hash_including(token_url: updated_token_url), anything).and_return(oauth_helper)
        allow(oauth_helper).to receive(:oauth2_client).and_return(oauth2_client)
        allow(OAuth2::AccessToken).to receive(:from_hash).and_return(oauth2_access_token)
        allow(oauth2_access_token).to receive(:refresh!).and_raise(StandardError.new('OAUTH Exception'))

        allow(Rails.logger).to receive(:error)
        allow(NewRelic::Agent).to receive(:notice_error)

        # ACT
        returned_token = credential.access_token

        # ASSERT
        expect(returned_token).to be_nil
        expect(Rails.logger).to have_received(:error).with(/[OAuth Refresh Failed]/)
        expect(NewRelic::Agent).to have_received(:notice_error) do |error, options|
          expect(error).to be_a(Workflow::Exceptions::Credential::InvalidRefreshToken)
          expect(options[:custom_params]).to include(
            component: 'credentials',
            operation: 'oauth_refresh',
            credential_id: credential.id,
            credential_name: credential.name,
            error_class: 'StandardError',
            error_message: 'OAUTH Exception',
            grant_type: ::Itil::CredentialsConstants::INVERTED_GRANT['auth_code'],
            req_type: ::Itil::CredentialsConstants::REQUEST_TYPE.invert['request_header'],
            token_url: updated_token_url
          )
        end
      end
    end

    describe '#persist_access_token' do
      let(:credential) do
        # Using Basic Auth (credential_type: 2) to avoid OAuth after_save callback
        credential_data = { 'credentials' => { 'username' => 'test_user', 'password' => 'test_pass' } }
        cred = Account.current.itil_credentials.new(name: Faker::Name.name, credential_type: 2, active: 1, credential_data: credential_data)
        cred.save
        cred
      end

      let(:token) { 'encrypted_token' }
      let(:expected_key) { Itil::RedisKeys::OAUTH2_CREDENTIAL % { account_id: Account.current.id, obj_id: credential.id } }

      before { allow(BaseRedis).to receive(:set_key_and_expiry) }

      it 'calculates expiry_seconds from expiry timestamp when present' do
        freeze_time = Time.zone.now
        allow(Time).to receive(:now).and_return(freeze_time)
        expiry_timestamp = (freeze_time + 1.hour).to_i

        credential.send(:persist_access_token, credential.id, token, expiry_timestamp)

        expect(BaseRedis).to have_received(:set_key_and_expiry).with(expected_key, token, 3600)
      end

      [nil, ''].each do |blank_expiry|
        it "uses DEFAULT_TOKEN_EXPIRY_SECONDS when expiry is #{blank_expiry.inspect}" do
          credential.send(:persist_access_token, credential.id, token, blank_expiry)

          expect(BaseRedis).to have_received(:set_key_and_expiry).with(expected_key, token, Itil::CredentialsConstants::DEFAULT_TOKEN_EXPIRY_SECONDS)
        end
      end
    end
  end
end

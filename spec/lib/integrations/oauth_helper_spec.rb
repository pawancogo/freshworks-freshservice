# frozen_string_literal: true
require 'spec_helper'

RSpec.describe Integrations::OauthHelper, type: :helper do
  setup :activate_authlogic

  it 'should get user info' do
    allow_any_instance_of(OutlookOauthProxy).to receive(:call).and_return(Faraday::Response.new(status: 200, body: user_info_hash.merge(token_response_hash)))
    user_info = Integrations::OauthHelper.get_microsoft_user_info('outlook', 'refresh_token', 'outlook')
    assert_equal 'test', user_info['displayName']
    assert_equal 'test@fdangrynerds.onmicrosoft.com', user_info['userPrincipalName']
  end

  it 'should get user info raises token error' do
    oauth_options = Integrations::OauthHelper.get_oauth_options('outlook')
    stub_request(:post, oauth_options[:token_url]).to_return(status: 401, body: error_hash)
    assert_raises(Integrations::OauthHelper::TokenInfoError) do
      Integrations::OauthHelper.get_microsoft_user_info('outlook', 'refresh_token', 'outlook')
    end
  end

  it 'should get user info raises user info error' do
    allow(Integrations::OauthHelper).to receive(:get_microsoft_graph_read_token).and_return(token_response_hash)
    stub_request(:get, MailboxConstants::GRAPH_ME_ENDPOINT).to_return(status: 401, body: error_hash)
    assert_raises(Integrations::OauthHelper::UserInfoError) do
      Integrations::OauthHelper.get_microsoft_user_info('outlook', 'refresh_token', 'outlook')
    end
  end

  private

  def user_info_hash
    {
      '@odata.context' => 'https://graph.microsoft.com/v1.0/$metadata#users/$entity',
      'businessPhones' => [],
      'displayName' => 'test',
      'givenName' => nil,
      'jobTitle' => nil,
      'mail' => 'test@angrynerds.in',
      'mobilePhone' => nil,
      'officeLocation' => nil,
      'preferredLanguage' => 'en-US',
      'surname' => nil,
      'userPrincipalName' => 'test@fdangrynerds.onmicrosoft.com',
      'id' => 'c05ac9aa-a77a-4465-b5ca-5885b644c6ea'
    }
  end

  def error_hash
    {
      'error' => {
        'code' => 'InvalidAuthenticationToken',
        'message' => 'Access token validation failure. Invalid audience.'
      }
    }.to_json
  end

  def token_response_hash
    {
      'token_type' => 'Bearer',
      'scope' => 'scope',
      'expires_in' => 1000,
      'ext_expires_in' => 1000,
      'access_token' => 'access_token',
      'refresh_token' => 'refresh_token'
    }
  end

  describe '#get_oauth_access_token' do
    include Integrations::OauthHelper

    let(:oauth_token) { 'test_oauth_token' }
    let(:oauth_token_secret) { 'test_oauth_token_secret' }
    let(:oauth_keys) { { 'consumer_token' => 'consumer_key', 'consumer_secret' => 'consumer_secret' } }
    let(:oauth_options) { { site: 'https://api.twitter.com', request_token_path: '/oauth/request_token' } }
    let(:consumer) { double('OAuth::Consumer') }
    let(:access_token) { double('OAuth::AccessToken') }

    before do
      allow(Integrations::OauthHelper).to receive(:get_oauth_keys).with('google').and_return(oauth_keys)
      allow(Integrations::OauthHelper).to receive(:get_oauth_options).with('google').and_return(oauth_options)
      allow(OAuth::Consumer).to receive(:new).with(oauth_keys['consumer_token'], oauth_keys['consumer_secret'], oauth_options).and_return(consumer)
      allow(OAuth::AccessToken).to receive(:from_hash).and_return(access_token)
    end

    it 'creates OAuth access token with correct flow and returns token' do
      expected_token_hash = {
        oauth_token: oauth_token,
        oauth_token_secret: oauth_token_secret
      }

      expect(Integrations::OauthHelper).to receive(:get_oauth_keys).with('google')
      expect(Integrations::OauthHelper).to receive(:get_oauth_options).with('google')
      expect(OAuth::Consumer).to receive(:new).with(oauth_keys['consumer_token'], oauth_keys['consumer_secret'], oauth_options)
      expect(OAuth::AccessToken).to receive(:from_hash).with(consumer, expected_token_hash)

      result = get_oauth_access_token(oauth_token, oauth_token_secret)
      expect(result).to eq(access_token)
    end

    it 'handles nil token parameters gracefully' do
      expected_hash_nil_token = { oauth_token: nil, oauth_token_secret: oauth_token_secret }
      expect(OAuth::AccessToken).to receive(:from_hash).with(consumer, expected_hash_nil_token).and_return(access_token)

      result = get_oauth_access_token(nil, oauth_token_secret)
      expect(result).to eq(access_token)
    end

    it 'handles nil secret parameters gracefully' do
      expected_hash_nil_secret = { oauth_token: 'valid_secret', oauth_token_secret: nil }
      expect(OAuth::AccessToken).to receive(:from_hash).with(consumer, expected_hash_nil_secret).and_return(access_token)

      result = get_oauth_access_token('valid_secret', nil)
      expect(result).to eq(access_token)
    end
  end

  describe '#get_oauth1_response' do
    include Integrations::OauthHelper

    let(:app_name) { 'twitter' }
    let(:method) { :get }
    let(:url) { 'https://api.twitter.com/1.1/statuses/home_timeline.json' }
    let(:body) { 'test_body' }
    let(:headers) { { 'Content-Type' => 'application/json' } }
    let(:account) { double('Account') }
    let(:installed_app) { double('installed_app', configs: { inputs: { 'oauth_token' => 'token', 'oauth_token_secret' => 'secret' } }) }
    let(:oauth_options) { { site: 'https://api.twitter.com' } }
    let(:oauth_keys) { { 'consumer_token' => 'consumer_key', 'consumer_secret' => 'consumer_secret' } }
    let(:consumer) { double('OAuth::Consumer') }
    let(:access_token) { double('OAuth::AccessToken') }
    let(:response) { double('response') }

    let(:params) do
      {
        app_name: app_name,
        method: method,
        url: url,
        body: body,
        headers: headers
      }
    end

    before do
      allow(Account).to receive(:current).and_return(account)
      allow(Integrations::OauthHelper).to receive(:get_oauth_options).with(app_name).and_return(oauth_options)
      allow(Integrations::OauthHelper).to receive(:get_oauth_keys).with(app_name).and_return(oauth_keys)
      allow(OAuth::Consumer).to receive(:new).with(oauth_keys['consumer_token'], oauth_keys['consumer_secret'], oauth_options).and_return(consumer)
      allow(account).to receive(:installed_app_data).with(app_name).and_return(installed_app)
      allow(OAuth::AccessToken).to receive(:new).and_return(access_token)
      allow(consumer).to receive(:request).and_return(response)
    end

    it 'processes OAuth1 request with complete authentication flow and returns response' do
      expect(Integrations::OauthHelper).to receive(:get_oauth_options).with(app_name)
      expect(Integrations::OauthHelper).to receive(:get_oauth_keys).with(app_name)
      expect(OAuth::Consumer).to receive(:new).with(oauth_keys['consumer_token'], oauth_keys['consumer_secret'], oauth_options)
      expect(account).to receive(:installed_app_data).with(app_name)
      expect(OAuth::AccessToken).to receive(:new).with(
        consumer,
        installed_app.configs[:inputs]['oauth_token'],
        installed_app.configs[:inputs]['oauth_token_secret']
      )
      expect(consumer).to receive(:request).with(method, url, access_token, {}, body, headers)

      result = get_oauth1_response(params)
      expect(result).to eq(response)
    end

    it 'uses provided installed_app instead of fetching from account' do
      custom_installed_app = double('custom_installed_app', configs: { inputs: { 'oauth_token' => 'custom_token', 'oauth_token_secret' => 'custom_secret' } })
      params_with_installed_app = params.merge(installed_app: custom_installed_app)

      expect(account).not_to receive(:installed_app_data)
      expect(OAuth::AccessToken).to receive(:new).with(
        consumer,
        custom_installed_app.configs[:inputs]['oauth_token'],
        custom_installed_app.configs[:inputs]['oauth_token_secret']
      )

      get_oauth1_response(params_with_installed_app)
    end

    it 'handles various HTTP methods and edge case parameters' do
      # Test different HTTP methods
      [:post, :put, :delete].each do |http_method|
        expect(consumer).to receive(:request).with(http_method, url, access_token, {}, body, headers)
        get_oauth1_response(params.merge(method: http_method))
      end

      # Test nil body and empty headers
      expect(consumer).to receive(:request).with(method, url, access_token, {}, nil, {})
      result = get_oauth1_response(params.merge(body: nil, headers: {}))
      expect(result).to eq(response)
    end
  end

  describe '.get_oauth_keys' do
    let(:config_path) { Rails.root.join('config/oauth_config.yml').to_s }
    let(:config_data) do
      {
        'test' => {
          'google' => {
            'consumer_token' => 'google_key',
            'consumer_secret' => 'google_secret'
          },
          'twitter' => {
            'consumer_token' => 'twitter_key',
            'consumer_secret' => 'twitter_secret',
            'app_options' => {
              'custom_app' => {
                'custom_option' => 'custom_value'
              }
            }
          }
        },
        'production' => {
          'google' => {
            'consumer_token' => 'prod_google_key',
            'consumer_secret' => 'prod_google_secret'
          }
        }
      }
    end

    it 'returns entire key_hash when provider is blank and loads config correctly' do
      allow(YAML).to receive(:load_file).with(config_path).and_return(config_data)

      # Test nil provider
      result = Integrations::OauthHelper.get_oauth_keys(nil)
      expect(result).to eq(config_data['test'])

      # Test empty string provider
      result = Integrations::OauthHelper.get_oauth_keys('')
      expect(result).to eq(config_data['test'])
    end

    context 'when provider is present' do
      context 'without app_name' do
        it 'returns provider specific configuration' do
          allow(YAML).to receive(:load_file).with(config_path).and_return(config_data)

          result = Integrations::OauthHelper.get_oauth_keys('google')
          expect(result).to eq(config_data['test']['google'])
        end

        it 'returns nil for non-existent provider' do
          allow(YAML).to receive(:load_file).with(config_path).and_return(config_data)

          result = Integrations::OauthHelper.get_oauth_keys('non_existent')
          expect(result).to be_nil
        end
      end

      context 'with app_name and app_options present' do
        let(:provider) { 'twitter' }
        let(:app_name) { 'custom_app' }

        before do
          allow($stdout).to receive(:puts)
          allow(YAML).to receive(:load_file).with(config_path).and_return(config_data)
        end

        it 'merges app_options into options' do
          result = Integrations::OauthHelper.get_oauth_keys(provider, app_name)
          expected_result = {
            'consumer_token' => 'twitter_key',
            'consumer_secret' => 'twitter_secret',
            'options' => {
              'custom_option' => 'custom_value'
            }
          }
          expect(result).to eq(expected_result)
        end

        it 'initializes options hash when nil' do
          modified_config = JSON.parse(config_data.to_json) # Deep copy
          modified_config['test']['twitter']['options'] = nil
          allow(YAML).to receive(:load_file).with(config_path).and_return(modified_config)
          result = Integrations::OauthHelper.get_oauth_keys(provider, app_name)
          expect(result['options']).to be_a(Hash)
          expect(result['options']['custom_option']).to eq('custom_value')
        end

        it 'removes app_options from result' do
          result = Integrations::OauthHelper.get_oauth_keys(provider, app_name)
          expect(result).not_to have_key('app_options')
        end

        it 'outputs debug information' do
          expect($stdout).to receive(:puts).with(/key_hash:/)
          Integrations::OauthHelper.get_oauth_keys(provider, app_name)
        end

        context 'when app_options does not contain the specified app_name' do
          let(:app_name) { 'non_existent_app' }

          it 'handles missing app_name gracefully' do
            expect { Integrations::OauthHelper.get_oauth_keys(provider, app_name) }.to raise_error(TypeError)
          end
        end

        context 'when provider exists but has no app_options' do
          let(:provider) { 'google' }
          let(:app_name) { 'any_app' }

          it 'returns provider config without modification' do
            result = Integrations::OauthHelper.get_oauth_keys(provider, app_name)
            expect(result).to eq(config_data['test']['google'])
          end
        end
      end
    end

    context 'when YAML file does not exist' do
      before do
        allow(YAML).to receive(:load_file).and_raise(Errno::ENOENT.new('No such file'))
      end

      it 'raises file not found error' do
        expect { Integrations::OauthHelper.get_oauth_keys('google') }.to raise_error(Errno::ENOENT)
      end
    end

    context 'when YAML file is malformed' do
      before do
        allow(YAML).to receive(:load_file).and_raise(Psych::SyntaxError.new('malformed YAML', 1, 1, 0, 'test', 'context'))
      end

      it 'raises YAML syntax error' do
        expect { Integrations::OauthHelper.get_oauth_keys('google') }.to raise_error(Psych::SyntaxError)
      end
    end

    context 'when Rails.env returns different environment' do
      before do
        allow(Rails).to receive(:env).and_return(ActiveSupport::StringInquirer.new('production'))
        allow(YAML).to receive(:load_file).with(config_path).and_return(config_data)
      end

      it 'uses correct environment configuration' do
        result = Integrations::OauthHelper.get_oauth_keys('google')
        expect(result['consumer_token']).to eq('prod_google_key')
      end
    end
  end
end

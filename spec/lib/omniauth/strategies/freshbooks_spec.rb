# frozen_string_literal: true
require 'spec_helper'

describe OmniAuth::Strategies::Freshbooks, type: :strategy do
  setup :activate_authlogic

  let(:fresh_strategy) { Class.new(OmniAuth::Strategies::Freshbooks) }

  before do
    OmniAuth.config.test_mode = true
  end

  after do
    OmniAuth.config.test_mode = false
  end

  describe '#info' do
    let(:instance) { fresh_strategy.new('client_id', 'client_secret') }
    let(:mock_raw_info) do
      {
        'id' => '12345',
        'email' => 'user@freshbooks.com',
        'name' => 'John Doe'
      }
    end

    before do
      allow(instance).to receive(:raw_info).and_return(mock_raw_info)
    end

    it 'returns user info with email and name fields' do
      info_result = instance.info

      expect(info_result[:email]).to eq('user@freshbooks.com')
      expect(info_result[:first_name]).to eq('John Doe')
      expect(info_result[:last_name]).to eq('John Doe')
    end

    context 'when raw_info has different name' do
      before do
        mock_raw_info['name'] = 'Jane Smith'
      end

      it 'uses the name from raw_info for both first and last name' do
        info_result = instance.info

        expect(info_result[:first_name]).to eq('Jane Smith')
        expect(info_result[:last_name]).to eq('Jane Smith')
      end
    end
  end

  describe '#extra' do
    let(:instance) { fresh_strategy.new('client_id', 'client_secret') }
    let(:mock_raw_info) { { 'id' => '123', 'email' => 'test@freshbooks.com' } }

    before do
      allow(instance).to receive(:raw_info).and_return(mock_raw_info)
    end

    it 'includes raw_info in extra hash' do
      extra_result = instance.extra

      expect(extra_result['raw_info']).to eq(mock_raw_info)
    end

    context 'when raw_info contains user data' do
      before do
        mock_raw_info.merge!({
          'name' => 'Test User',
          'business_memberships' => [{ 'id' => 'biz123' }]
        })
      end

      it 'preserves all raw_info data in extra hash' do
        extra_result = instance.extra

        expect(extra_result['raw_info']['name']).to eq('Test User')
        expect(extra_result['raw_info']['business_memberships']).to eq([{ 'id' => 'biz123' }])
      end
    end
  end

  describe '#authorize_params' do
    let(:instance) { fresh_strategy.new('client_id', 'client_secret') }
    let(:mock_request) { double('request') }

    before do
      allow(instance).to receive(:request).and_return(mock_request)
      allow(instance).to receive(:super).and_return({})
    end

    context 'when request has state parameter' do
      before do
        allow(mock_request).to receive(:params).and_return({ 'state' => 'test_state_123' })
      end

      it 'sets state parameter from request and removes scope' do
        params = instance.authorize_params

        expect(params[:state]).to eq('test_state_123')
        expect(params[:scope]).to be_nil
      end
    end

    context 'when request has no state parameter' do
      before do
        allow(mock_request).to receive(:params).and_return({})
      end

      it 'sets state to nil and removes scope' do
        params = instance.authorize_params

        expect(params[:state]).to be_nil
        expect(params[:scope]).to be_nil
      end
    end
  end

  describe '#raw_info' do
    let(:instance) { fresh_strategy.new('client_id', 'client_secret') }
    let(:mock_access_token) { double('access_token') }
    let(:mock_response) { double('response') }
    let(:expected_user_info) do
      {
        'id' => '98765',
        'email' => 'admin@freshbooks.com',
        'name' => 'Admin User',
        'business_memberships' => [
          { 'id' => 'business123', 'role' => 'owner' }
        ]
      }
    end

    before do
      allow(instance).to receive(:access_token).and_return(mock_access_token)
      allow(mock_access_token).to receive(:get)
        .with('https://api.freshbooks.com/auth/api/v1/users/me', { headers: { 'Api-Version' => 'alpha' } })
        .and_return(mock_response)
      allow(mock_response).to receive(:parsed).and_return({ 'response' => expected_user_info })
    end

    it 'fetches user info from FreshBooks API and memoizes result' do
      result1 = instance.raw_info
      expect(result1).to eq(expected_user_info)

      result2 = instance.raw_info
      expect(result2).to eq(expected_user_info)

      expect(mock_access_token).to have_received(:get).once
    end

    it 'uses correct API version header' do
      instance.raw_info

      expect(mock_access_token).to have_received(:get)
        .with('https://api.freshbooks.com/auth/api/v1/users/me', { headers: { 'Api-Version' => 'alpha' } })
    end
  end

  describe '#full_host' do
    let(:instance) { fresh_strategy.new('client_id', 'client_secret') }

    before do
      allow(AppConfig).to receive(:[]).with('integrations_url').and_return({
        'development' => 'http://localhost:3000',
        'test' => 'http://test.example.com',
        'production' => 'https://integrations.freshbooks.com'
      })
    end

    context 'in development environment' do
      before do
        allow(Rails).to receive(:env).and_return(ActiveSupport::StringInquirer.new('development'))
      end

      it 'returns development integrations URL' do
        expect(instance.full_host).to eq('http://localhost:3000')
      end
    end

    context 'in production environment' do
      before do
        allow(Rails).to receive(:env).and_return(ActiveSupport::StringInquirer.new('production'))
      end

      it 'returns production integrations URL' do
        expect(instance.full_host).to eq('https://integrations.freshbooks.com')
      end
    end
  end

  describe '#callback_url' do
    let(:instance) { fresh_strategy.new('client_id', 'client_secret') }

    before do
      allow(instance).to receive(:full_host).and_return('https://integrations.example.com')
      allow(instance).to receive(:script_name).and_return('/app')
      allow(instance).to receive(:callback_path).and_return('/auth/freshbooks/callback')
      allow(instance).to receive(:query_string).and_return('?param1=value1&param2=value2')
    end

    context 'when include_query_string is true' do
      it 'constructs callback URL with query string and converts localhost to https' do
        result = instance.callback_url(true)

        expect(result).to eq('https://integrations.example.com/app/auth/freshbooks/callback?param1=value1&param2=value2')
      end
    end

    context 'when include_query_string is false' do
      it 'constructs callback URL without query string' do
        result = instance.callback_url(false)

        expect(result).to eq('https://integrations.example.com/app/auth/freshbooks/callback')
      end
    end

    context 'when callback URL contains localhost with http' do
      before do
        allow(instance).to receive(:full_host).and_return('http://localhost:3000')
      end

      it 'converts http://localhost to https://localhost for FreshBooks compatibility' do
        result = instance.callback_url(true)

        expect(result).to eq('https://localhost:3000/app/auth/freshbooks/callback?param1=value1&param2=value2')
      end
    end

    context 'when callback URL already uses https localhost' do
      before do
        allow(instance).to receive(:full_host).and_return('https://localhost:3000')
      end

      it 'preserves https://localhost without modification' do
        result = instance.callback_url(true)

        expect(result).to eq('https://localhost:3000/app/auth/freshbooks/callback?param1=value1&param2=value2')
      end
    end
  end

  describe '#build_access_token' do
    let(:instance) { fresh_strategy.new('client_id', 'client_secret') }
    let(:mock_request) { double('request') }
    let(:mock_client) { double('client') }
    let(:mock_auth_code) { double('auth_code') }
    let(:mock_token) { double('token') }
    let(:mock_token_params) { double('token_params') }

    before do
      allow(instance).to receive(:request).and_return(mock_request)
      allow(instance).to receive(:client).and_return(mock_client)
      allow(instance).to receive(:callback_url).and_return('https://example.com/auth/freshbooks/callback?code=abc123&state=xyz')
      allow(instance).to receive(:token_params).and_return(mock_token_params)
      allow(mock_token_params).to receive(:to_hash).with(symbolize_keys: true).and_return({})
      allow(instance).to receive(:options).and_return(double(auth_token_params: {}))
      allow(instance).to receive(:deep_symbolize).and_return({})
      allow(mock_client).to receive(:auth_code).and_return(mock_auth_code)
    end

    context 'when callback URL has trailing question mark' do
      before do
        allow(mock_request).to receive(:params).and_return({ 'code' => 'auth_code_123' })
        allow(instance).to receive(:callback_url).and_return('https://example.com/auth/freshbooks/callback?')
        allow(mock_auth_code).to receive(:get_token).and_return(mock_token)
      end

      it 'preserves trailing question mark in redirect_uri' do
        instance.build_access_token

        expect(mock_auth_code).to have_received(:get_token)
          .with('auth_code_123', { redirect_uri: 'https://example.com/auth/freshbooks/callback?' }, {})
      end
    end

    context 'when callback URL has code and state parameters' do
      before do
        allow(mock_request).to receive(:params).and_return({ 'code' => 'auth_code_456' })
        allow(instance).to receive(:callback_url).and_return('https://example.com/auth/freshbooks/callback?code=old_code&state=old_state&other=param')
        allow(mock_auth_code).to receive(:get_token).and_return(mock_token)
      end

      it 'removes code and state parameters from redirect_uri' do
        instance.build_access_token

        expect(mock_auth_code).to have_received(:get_token)
          .with('auth_code_456', { redirect_uri: 'https://example.com/auth/freshbooks/callback?&other=param' }, {})
      end
    end

    context 'when callback URL ends with question mark after parameter removal' do
      before do
        allow(mock_request).to receive(:params).and_return({ 'code' => 'auth_code_789' })
        allow(instance).to receive(:callback_url).and_return('https://example.com/auth/freshbooks/callback?code=remove_me')
        allow(mock_auth_code).to receive(:get_token).and_return(mock_token)
      end

      it 'removes trailing question mark from redirect_uri' do
        instance.build_access_token

        expect(mock_auth_code).to have_received(:get_token)
          .with('auth_code_789', { redirect_uri: 'https://example.com/auth/freshbooks/callback' }, {})
      end
    end

    it 'returns the access token from OAuth client' do
      allow(mock_request).to receive(:params).and_return({ 'code' => 'test_code' })
      allow(mock_auth_code).to receive(:get_token).and_return(mock_token)

      result = instance.build_access_token

      expect(result).to eq(mock_token)
    end
  end
end

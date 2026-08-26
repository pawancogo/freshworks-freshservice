# frozen_string_literal: true
require 'spec_helper'

describe OmniAuth::Strategies::Salesforce, type: :strategy do
  setup :activate_authlogic

  let(:salesforce_strategy) { Class.new(OmniAuth::Strategies::Salesforce) }

  before do
    OmniAuth.config.test_mode = true
  end

  after do
    OmniAuth.config.test_mode = false
  end

  describe '#auth_hash' do
    let(:instance) { salesforce_strategy.new('client_id', 'client_secret') }
    let(:client_secret) { 'test_client_secret' }
    let(:user_id) { 'https://login.salesforce.com/id/00Dxx0000000000EAA/005xx000000000TAAQ' }
    let(:issued_at) { '1234567890' }
    let(:valid_signature) { Base64.strict_encode64(OpenSSL::HMAC.digest('sha256', client_secret, user_id + issued_at)) }
    let(:mock_access_token) { double('access_token') }

    before do
      allow(instance).to receive(:access_token).and_return(mock_access_token)
      allow(instance).to receive(:options).and_return(double('options',
        client_secret: client_secret,
        :[] => 'salesforce',
        skip_info?: false
      ))
      allow(mock_access_token).to receive(:params).and_return({
        'id' => user_id,
        'issued_at' => issued_at,
        'signature' => valid_signature
      })
      # Minimal stubbing for framework methods that get called via super
      allow(mock_access_token).to receive(:options).and_return({})
      allow(mock_access_token).to receive(:[]).with('id').and_return(user_id)
      allow(mock_access_token).to receive(:token).and_return('test_token')
      allow(mock_access_token).to receive(:expires?).and_return(false)
      allow(mock_access_token).to receive(:refresh_token).and_return(nil)
      allow(mock_access_token).to receive(:post).and_return(double('response', parsed: {
        'id' => '12345',
        'display_name' => 'Test User',
        'photos' => { 'thumbnail' => 'https://test.com/photo.jpg' },
        'urls' => { 'profile' => 'https://test.com/profile' }
      }))
    end

    context 'when signature validation passes' do
      it 'validates signature and calls parent auth_hash method' do
        result = instance.auth_hash

        # Verify the method returns a hash (from the parent auth_hash)
        expect(result).to be_a(Hash)
        expect(result).to have_key('provider')
        expect(result).to have_key('uid')
        expect(result).to have_key('info')
        expect(result).to have_key('credentials')
        expect(result).to have_key('extra')
      end
    end

    context 'when signature validation fails' do
      let(:invalid_signature) { 'invalid_signature' }

      before do
        allow(mock_access_token).to receive(:params).and_return({
          'id' => user_id,
          'issued_at' => issued_at,
          'signature' => invalid_signature
        })
      end

      it 'raises authentication failure when signature does not match' do
        expect(instance).to receive(:fail!).with("Salesforce user id did not match signature!")

        instance.auth_hash
      end
    end
  end

  describe '#info' do
    let(:instance) { salesforce_strategy.new('client_id', 'client_secret') }
    let(:mock_raw_info) do
      {
        'display_name' => 'John Doe',
        'email' => 'john.doe@salesforce.com',
        'nick_name' => 'johndoe',
        'first_name' => 'John',
        'last_name' => 'Doe',
        'photos' => { 'thumbnail' => 'https://salesforce.com/photo.jpg' },
        'urls' => { 'profile' => 'https://salesforce.com/profile' }
      }
    end

    before do
      allow(instance).to receive(:raw_info).and_return(mock_raw_info)
      allow(instance).to receive(:access_token).and_return(double('access_token', token: 'test_oauth_token'))
    end

    it 'returns user info with display_name mapped to name field' do
      info_result = instance.info

      expect(info_result['name']).to eq('John Doe')
      expect(info_result['email']).to eq('john.doe@salesforce.com')
      expect(info_result['nickname']).to eq('johndoe')
      expect(info_result['first_name']).to eq('John')
      expect(info_result['last_name']).to eq('Doe')
      expect(info_result['image']).to eq('https://salesforce.com/photo.jpg?oauth_token=test_oauth_token')
      expect(info_result['urls']).to eq({ 'profile' => 'https://salesforce.com/profile' })
    end

    context 'when raw_info has different user data' do
      before do
        mock_raw_info['display_name'] = 'Jane Smith'
        mock_raw_info['email'] = 'jane.smith@salesforce.com'
        mock_raw_info['photos']['thumbnail'] = 'https://salesforce.com/jane.jpg'
      end

      it 'uses the updated data from raw_info' do
        info_result = instance.info

        expect(info_result['name']).to eq('Jane Smith')
        expect(info_result['email']).to eq('jane.smith@salesforce.com')
        expect(info_result['image']).to eq('https://salesforce.com/jane.jpg?oauth_token=test_oauth_token')
      end
    end
  end

  describe '#credentials' do
    let(:instance) { salesforce_strategy.new('client_id', 'client_secret') }
    let(:oauth_token) { 'test_oauth_token_123' }
    let(:instance_url) { 'https://test.salesforce.com' }

    context 'when refresh token is present' do
      let(:refresh_token) { 'test_refresh_token_456' }

      before do
        mock_access_token = double('access_token',
          token: oauth_token,
          refresh_token: refresh_token,
          expires?: false,
          params: { 'instance_url' => instance_url }
        )
        allow(instance).to receive(:access_token).and_return(mock_access_token)
      end

      it 'returns credentials hash with token, instance_url, and refresh_token' do
        credentials_result = instance.credentials

        expect(credentials_result['token']).to eq(oauth_token)
        expect(credentials_result['instance_url']).to eq(instance_url)
        expect(credentials_result['refresh_token']).to eq(refresh_token)
      end
    end

    context 'when refresh token is not present' do
      before do
        mock_access_token = double('access_token',
          token: oauth_token,
          refresh_token: nil,
          expires?: false,
          params: { 'instance_url' => instance_url }
        )
        allow(instance).to receive(:access_token).and_return(mock_access_token)
      end

      it 'returns credentials hash with token and instance_url only' do
        credentials_result = instance.credentials

        expect(credentials_result['token']).to eq(oauth_token)
        expect(credentials_result['instance_url']).to eq(instance_url)
        expect(credentials_result).not_to have_key('refresh_token')
      end
    end
  end

  describe '#raw_info' do
    let(:instance) { salesforce_strategy.new('client_id', 'client_secret') }
    let(:user_id_url) { 'https://login.salesforce.com/id/00Dxx0000000000EAA/005xx000000000TAAQ' }
    let(:expected_user_info) do
      {
        'id' => '005xx000000000TAAQ',
        'display_name' => 'Salesforce User',
        'email' => 'user@salesforce.com',
        'first_name' => 'Salesforce',
        'last_name' => 'User',
        'photos' => { 'thumbnail' => 'https://salesforce.com/photo.jpg' }
      }
    end

    before do
      mock_response = double('response', parsed: expected_user_info)
      mock_access_token = double('access_token')
      allow(mock_access_token).to receive(:options).and_return({})
      allow(mock_access_token).to receive(:[]).with('id').and_return(user_id_url)
      allow(mock_access_token).to receive(:post).with(user_id_url).and_return(mock_response)
      allow(instance).to receive(:access_token).and_return(mock_access_token)
    end

    it 'sets header mode and fetches user info from Salesforce API' do
      result = instance.raw_info

      expect(result).to eq(expected_user_info)
      expect(instance.access_token.options[:mode]).to eq(:header)
    end

    it 'memoizes the result on subsequent calls' do
      result1 = instance.raw_info
      result2 = instance.raw_info

      expect(result1).to eq(expected_user_info)
      expect(result2).to eq(expected_user_info)
      expect(instance.access_token).to have_received(:post).once
    end
  end

  describe '#extra' do
    let(:instance) { salesforce_strategy.new('client_id', 'client_secret') }
    let(:mock_raw_info) do
      {
        'id' => '005xx000000000TAAQ',
        'display_name' => 'Test User',
        'email' => 'test@salesforce.com'
      }
    end
    let(:instance_url) { 'https://test.salesforce.com' }
    let(:signature) { 'test_signature_hash' }
    let(:issued_at) { '1234567890' }

    before do
      allow(instance).to receive(:raw_info).and_return(mock_raw_info)
      mock_access_token = double('access_token',
        params: {
          'instance_url' => instance_url,
          'signature' => signature,
          'issued_at' => issued_at
        }
      )
      allow(instance).to receive(:access_token).and_return(mock_access_token)
    end

    it 'merges raw_info with additional Salesforce-specific data' do
      extra_result = instance.extra

      expect(extra_result['id']).to eq('005xx000000000TAAQ')
      expect(extra_result['display_name']).to eq('Test User')
      expect(extra_result['email']).to eq('test@salesforce.com')
      expect(extra_result['instance_url']).to eq(instance_url)
      expect(extra_result['pod']).to eq(instance_url)
      expect(extra_result['signature']).to eq(signature)
      expect(extra_result['issued_at']).to eq(issued_at)
    end

    context 'when raw_info contains additional user data' do
      before do
        mock_raw_info.merge!({
          'organization_id' => '00Dxx0000000000EAA',
          'username' => 'testuser@salesforce.com'
        })
      end

      it 'preserves all raw_info data while adding Salesforce metadata' do
        extra_result = instance.extra

        expect(extra_result['organization_id']).to eq('00Dxx0000000000EAA')
        expect(extra_result['username']).to eq('testuser@salesforce.com')
        expect(extra_result['instance_url']).to eq(instance_url)
        expect(extra_result['pod']).to eq(instance_url)
        expect(extra_result['signature']).to eq(signature)
        expect(extra_result['issued_at']).to eq(issued_at)
      end
    end
  end
end

# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Citadel::Client, type: :lib do
  # Test data
  let(:client) { described_class.new }
  let(:mock_response) { instance_double('Faraday::Response', status: 200, body: '{"success": true}') }
  let(:private_key_content) { "-----BEGIN RSA PRIVATE KEY-----\nMIIEpAIBAAKCAQEA...\n-----END RSA PRIVATE KEY-----" }
  let(:base_url) { 'https://test.citadel.com' }
  let(:account_id) { 'dummy' }

  before do
    # Mock CITADEL_CONFIG constant
    stub_const('CITADEL_CONFIG', { base_url: base_url, account_id: account_id })

    # Stub BASE_URL constant after loading to use test value
    stub_const('Citadel::Constants::BASE_URL', base_url)
    stub_const('Citadel::Constants::ACCOUNT_ID', account_id)

    # Default mock for private key file reading (specific tests will override this)
    allow(File).to receive(:read).with('config/cert/citadel_private_key.pem').and_return(private_key_content)

    # Mock Rails logger
    allow(Rails.logger).to receive(:info)
    allow(Rails.logger).to receive(:error)

    # Mock CitadelProxy since Client uses it
    allow(CitadelProxy).to receive(:new).and_return(double(call: mock_response))
  end

  describe '#create_mapping' do
    let(:valid_params) do
      {
        targetShell: 'default',
        tenantId: '12345',
        tenantDomain: 'test.freshservice.com',
        accountPlan: 1,
        product: 'freshservice'
      }
    end

    it 'creates citadel mapping successfully' do
      setup_api_test
      result = client.create_mapping(valid_params)
      expect(result).to eq(mock_response)
    end

    it 'validates required parameters' do
      invalid_params = { targetShell: 'default' }
      expect { client.create_mapping(invalid_params) }.to raise_error(ArgumentError, /Missing required parameters/)
    end
  end

  describe '#update_mapping' do
    let(:mapping_id) { 'mapping_123' }
    let(:update_params) { { tenantDomain: 'new.freshservice.com' } }

    it 'updates citadel mapping successfully' do
      setup_api_test
      result = client.update_mapping(mapping_id, update_params)
      expect(result).to eq(mock_response)
    end

  end

  describe '#get_mapping_by_tenant_id' do
    let(:tenant_id) { '12345' }

    it 'retrieves mapping by tenant ID successfully' do
      setup_api_test
      result = client.get_mapping_by_tenant_id(tenant_id)
      expect(result).to eq(mock_response)
    end

  end

  describe '#delete_mapping' do
    let(:mapping_id) { 'mapping_123' }

    it 'deletes citadel mapping successfully' do
      setup_api_test
      result = client.delete_mapping(mapping_id)
      expect(result).to eq(mock_response)
    end

  end

  describe '#headers' do
    it 'generates headers with JWT token' do
      allow(client).to receive(:generate_jwt_token).and_return('test-jwt-token')
      headers = client.send(:headers)
      expect(headers['Authorization']).to eq('Bearer test-jwt-token')
      expect(headers['Content-Type']).to eq('application/json')
      expect(headers['X-FWI-Client-ID']).to eq('freshservice')
    end

    it 'raises error when header generation fails' do
      allow(client).to receive(:generate_jwt_token).and_raise(StandardError, 'Unexpected error')
      expect(Rails.logger).to receive(:error).with(/Failed to build headers/)
      expect { client.send(:headers) }.to raise_error(StandardError, 'Unexpected error')
    end
  end

  describe '#make_request' do
    it 'handles successful API requests' do
      setup_api_test
      result = client.send(:make_request, :get, '/test')
      expect(result).to eq(mock_response)
    end

    it 'handles requests with query parameters' do
      setup_api_test
      query_params = { tenantId: '123' }
      expect(CitadelProxy).to receive(:new).with(
        request_method: :get,
        url: "#{base_url}/test",
        headers: {
          'Authorization' => 'Bearer test-jwt-token',
          'Content-Type' => 'application/json',
          'X-FWI-Client-ID' => 'freshservice'
        },
        body: nil,
        params: query_params,
        handler_type: :citadel
      ).and_return(double(call: mock_response))
      result = client.send(:make_request, :get, '/test', nil, query_params)
      expect(result).to eq(mock_response)
    end

    it 'logs error and raises when API request fails' do
      allow(client).to receive(:generate_jwt_token).and_return('test-jwt-token')
      allow(CitadelProxy).to receive(:new).and_raise(StandardError, 'Network error')
      expect(Rails.logger).to receive(:error).with(/Error occurred citadel API request/)
      expect { client.send(:make_request, :get, '/test') }.to raise_error(StandardError, 'Network error')
    end
  end

  describe '#validate_required_params' do
    it 'passes validation when all required parameters are present' do
      params = { param1: 'value1', param2: 'value2' }
      required = %i[param1 param2]
      expect { client.send(:validate_required_params, params, required) }.not_to raise_error
    end

    it 'raises error when required parameters are missing' do
      params = { param1: 'value1' }
      required = %i[param1 param2]
      expect { client.send(:validate_required_params, params, required) }.to raise_error(ArgumentError, 'Missing required parameters: param2')
    end

    it 'raises error when required parameters are empty' do
      params = { param1: '', param2: 'value2' }
      required = %i[param1 param2]
      expect { client.send(:validate_required_params, params, required) }.to raise_error(ArgumentError, 'Missing required parameters: param1')
    end
  end

  describe '#generate_jwt_token' do
    it 'generates a valid JWT token using constants' do
      mock_private_key = instance_double('OpenSSL::PKey::RSA')
      allow(client).to receive(:private_key).and_return(mock_private_key)

      freeze_time = Time.zone.now
      allow(Time).to receive(:now).and_return(freeze_time)

      expected_payload = {
        iat: freeze_time.to_i,
        exp: freeze_time.to_i + 30.minutes.to_i,
        user_id: described_class::USER_ID,
        product: described_class::SERVICE_NAME,
        account_id: account_id
      }

      expected_headers = {
        alg: described_class::ALGORITHM,
        typ: 'JWT',
        kid: described_class::JWT_KID
      }

      expect(JWT).to receive(:encode).with(expected_payload, mock_private_key, described_class::ALGORITHM, expected_headers).and_return('mock-jwt-token')

      result = client.send(:generate_jwt_token)
      expect(result).to eq('mock-jwt-token')
    end

    it 'raises error when JWT encoding fails' do
      mock_private_key = instance_double('OpenSSL::PKey::RSA')
      allow(client).to receive(:private_key).and_return(mock_private_key)
      allow(JWT).to receive(:encode).and_raise(StandardError, 'JWT encoding error')

      expect(Rails.logger).to receive(:error).with(/Failed to generate JWT token/)
      expect { client.send(:generate_jwt_token) }.to raise_error(StandardError, 'JWT encoding error')
    end
  end

  describe '#private_key' do
    it 'caches the private key after first load' do
      mock_key = instance_double('OpenSSL::PKey::RSA')
      allow(client).to receive(:generate_private_key_from_public).and_return(mock_key).once

      # First call should load the key
      result1 = client.send(:private_key)
      # Second call should use cached key
      result2 = client.send(:private_key)

      expect(result1).to eq(mock_key)
      expect(result2).to eq(mock_key)
    end
  end

  describe '#generate_private_key_from_public' do
    it 'loads private key from file successfully' do
      mock_rsa_key = instance_double('OpenSSL::PKey::RSA')
      expect(File).to receive(:read).with('config/cert/citadel_private_key.pem').and_return(private_key_content)
      expect(OpenSSL::PKey::RSA).to receive(:new).with(private_key_content).and_return(mock_rsa_key)

      result = client.send(:generate_private_key_from_public)
      expect(result).to eq(mock_rsa_key)
    end

    it 'logs error and raises when file reading fails' do
      allow(File).to receive(:read).with('config/cert/citadel_private_key.pem').and_raise(Errno::ENOENT, 'File not found')
      expect(Rails.logger).to receive(:error).with(/Failed to load private key/)

      expect { client.send(:generate_private_key_from_public) }.to raise_error(Errno::ENOENT)
    end

    it 'logs error and raises when key parsing fails' do
      expect(File).to receive(:read).with('config/cert/citadel_private_key.pem').and_return('invalid key content')
      expect(OpenSSL::PKey::RSA).to receive(:new).with('invalid key content').and_raise(OpenSSL::PKey::RSAError, 'Invalid key')
      expect(Rails.logger).to receive(:error).with(/Failed to load private key/)

      expect { client.send(:generate_private_key_from_public) }.to raise_error(OpenSSL::PKey::RSAError)
    end
  end

  def setup_api_test
    allow(client).to receive(:generate_jwt_token).and_return('test-jwt-token')
    allow(CitadelProxy).to receive(:new).and_return(double(call: mock_response))
  end
end

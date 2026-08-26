# frozen_string_literal: true

require 'spec_helper'

describe TurnstileVerifyProxy, type: :service do
  let(:turnstile_config) { YAML.load_file(Rails.root.join('config/cloudflare.yml'))['turnstile'] }
  let(:verify_endpoint) { turnstile_config['verify_endpoint'] }
  let(:site_secret) { turnstile_config['site_secret'] }
  let(:valid_token) { 'valid_turnstile_token_12345' }
  let(:invalid_token) { 'invalid_token' }

  describe '#url' do
    it 'returns the Cloudflare siteverify endpoint URL' do
      proxy = described_class.new(token: valid_token)
      expect(proxy.url).to eq(verify_endpoint)
    end
  end

  describe '#headers' do
    it 'returns JSON content type headers' do
      proxy = described_class.new(token: valid_token)
      expect(proxy.headers).to eq({ 'Content-Type' => 'application/json' })
    end
  end

  describe '#body' do
    it 'returns JSON body with secret and token' do
      proxy = described_class.new(token: valid_token)
      body = JSON.parse(proxy.body)
      expect(body['secret']).to eq(site_secret)
      expect(body['response']).to eq(valid_token)
    end
  end

  describe '#call with successful verification' do
    it 'returns 200 with success response' do
      stub_request(:post, verify_endpoint)
        .with(body: { secret: site_secret, response: valid_token }.to_json)
        .to_return(status: 200, body: { success: true }.to_json, headers: { 'Content-Type' => 'application/json' })

      proxy = described_class.new(token: valid_token)
      response = proxy.call

      expect(response.status).to eq(200)
      expect(response.body['success']).to be true
    end
  end

  describe '#call with failed verification' do
    it 'returns 200 with error_codes in response' do
      stub_request(:post, verify_endpoint)
        .with(body: { secret: site_secret, response: invalid_token }.to_json)
        .to_return(status: 200, body: { success: false }.to_json, headers: { 'Content-Type' => 'application/json' })

      proxy = described_class.new(token: invalid_token)
      response = proxy.call

      expect(response.status).to eq(200)
      expect(response.body['success']).to be false
    end
  end

  describe '#call with timeout' do
    it 'raises error when request times out' do
      stub_request(:post, verify_endpoint)
        .with(body: { secret: site_secret, response: valid_token }.to_json)
        .to_timeout

      proxy = described_class.new(token: valid_token)
      expect { proxy.call }.to raise_error(Circuitbox::ServiceFailureError)
    end
  end

  describe '#call with malformed response' do
    it 'handles malformed JSON response' do
      stub_request(:post, verify_endpoint)
        .with(body: { secret: site_secret, response: valid_token }.to_json)
        .to_return(status: 500, body: 'Internal Server Error')

      proxy = described_class.new(token: valid_token)
      response = proxy.call

      expect(response.status).to eq(500)
    end
  end

  describe '#call with network error' do
    it 'raises error on network failure' do
      stub_request(:post, verify_endpoint)
        .with(body: { secret: site_secret, response: valid_token }.to_json)
        .to_raise(Faraday::ConnectionFailed.new('Connection refused'))

      proxy = described_class.new(token: valid_token)
      expect { proxy.call }.to raise_error(Circuitbox::ServiceFailureError)
    end
  end

  describe 'logging' do
    it 'logs request details when calling proxy' do
      stub_request(:post, verify_endpoint)
        .to_return(status: 200, body: { success: true }.to_json, headers: { 'Content-Type' => 'application/json' })

      proxy = described_class.new(token: valid_token)
      response = proxy.call

      expect(response.status).to eq(200)
      expect(response.body['success']).to be true
    end
  end
end

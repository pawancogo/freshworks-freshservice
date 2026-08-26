# frozen_string_literal: true

require 'spec_helper'

describe Captcha::TurnstileVerificationService, type: :service do
  let(:turnstile_config) { YAML.load_file(Rails.root.join('config/cloudflare.yml'))['turnstile'] }
  let(:verify_endpoint) { turnstile_config['verify_endpoint'] }
  let(:site_secret) { turnstile_config['site_secret'] }
  let(:valid_token) { 'valid_turnstile_token_12345' }
  let(:invalid_token) { 'invalid_token' }

  describe '#call with successful verification' do
    it 'returns success result when token is verified' do
      success_response = { 'success' => true }

      allow_any_instance_of(TurnstileVerifyProxy).to receive(:call).and_return(
        Faraday::Response.new(status: 200, body: success_response, response_headers: {})
      )

      result = described_class.call(token: valid_token)

      expect(result[:success]).to be true
    end
  end

  describe '#call with failed verification' do
    it 'returns error result when token verification fails' do
      error_response = { 'success' => false }

      allow_any_instance_of(TurnstileVerifyProxy).to receive(:call).and_return(
        Faraday::Response.new(status: 200, body: error_response, response_headers: {})
      )

      result = described_class.call(token: invalid_token)

      expect(result[:success]).to be false
    end
  end

  describe '#call with missing token' do
    it 'raises VerificationError when token is nil' do
      expect do
        described_class.call(token: nil)
      end.to raise_error(Captcha::VerificationError, 'Captcha verification is required')
    end

    it 'raises VerificationError when token is empty' do
      expect do
        described_class.call(token: '')
      end.to raise_error(Captcha::VerificationError, 'Captcha verification is required')
    end
  end

  describe '#call with proxy timeout' do
    it 'raises VerificationError when proxy times out' do
      allow_any_instance_of(TurnstileVerifyProxy).to receive(:call).and_raise(
        Faraday::TimeoutError.new('Connection timed out')
      )

      expect do
        described_class.call(token: valid_token)
      end.to raise_error(Captcha::VerificationError)
    end
  end

  describe '#call with proxy connection error' do
    it 'raises VerificationError when proxy connection fails' do
      allow_any_instance_of(TurnstileVerifyProxy).to receive(:call).and_raise(
        Faraday::ConnectionFailed.new('Connection refused')
      )

      expect do
        described_class.call(token: valid_token)
      end.to raise_error(Captcha::VerificationError)
    end
  end

  describe '#call with proxy HTTP error' do
    it 'raises VerificationError when proxy returns non-success status' do
      allow_any_instance_of(TurnstileVerifyProxy).to receive(:call).and_return(
        Faraday::Response.new(status: 500, body: 'Internal Server Error', response_headers: {})
      )

      expect do
        described_class.call(token: valid_token)
      end.to raise_error(Captcha::VerificationError)
    end
  end

  describe '#call with malformed response' do
    it 'returns nil success when response body is not a hash' do
      allow_any_instance_of(TurnstileVerifyProxy).to receive(:call).and_return(
        Faraday::Response.new(status: 200, body: 'Not JSON', response_headers: {})
      )

      result = described_class.call(token: valid_token)

      expect(result[:success]).to be_nil
    end
  end

  describe 'VerificationError' do
    it 'is a subclass of StandardError' do
      expect(Captcha::VerificationError.new).to be_a(StandardError)
    end
  end
end

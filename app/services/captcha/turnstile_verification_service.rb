# frozen_string_literal: true

module Captcha
  class TurnstileVerificationService < ApplicationService
    def initialize(token:)
      @token = token
    end

    def call
      raise Captcha::VerificationError, 'Captcha verification is required' if @token.blank?
      verify_token
    end

    private

    def verify_token
      response = TurnstileVerifyProxy.new(token: @token).call

      unless response.success?
        error_msg = "Turnstile verification failed with status #{response.status}"
        Rails.logger.error "[TURNSTILE] #{error_msg}"
        raise Captcha::VerificationError, error_msg
      end

      {
        success: response.body['success']
      }
    rescue Faraday::TimeoutError => e
      error_msg = "Turnstile verification timed out: #{e.message}"
      Rails.logger.error "[TURNSTILE] #{error_msg}"
      raise Captcha::VerificationError, error_msg
    rescue Faraday::ConnectionFailed => e
      error_msg = "Turnstile verification connection failed: #{e.message}"
      Rails.logger.error "[TURNSTILE] #{error_msg}"
      raise Captcha::VerificationError, error_msg
    end
  end
end

# frozen_string_literal: true
module DevopsPlatform
  class AccountService < ApplicationService
    attr_reader :operation, :payload, :options

    def initialize(account_id:, operation:, account_domain:, payload: {})
      @operation = operation
      @options = { account_domain: account_domain, account_id: account_id }
      @payload = payload
    end

    def call
      DevopsPlatform::ProxyService.new(
        payload,
        endpoint,
        http_method, options).perform
    end

    private

    def endpoint
      Constants::CHANNEL_URL + Constants::ENDPOINTS[:manage_account]
    end

    def http_method
      case operation
      when 'create'
        :POST
      when 'delete'
        :DELETE
      when 'update'
        :PATCH
      end
    end
  end
end

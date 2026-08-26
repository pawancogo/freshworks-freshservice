# frozen_string_literal: true
module DevopsPlatform
  class CredentialSyncService < ApplicationService
    include Constants
    attr_reader :args

    def initialize(args)
      @args = args
    end

    def call
      DevopsPlatform::ProxyService.new({version: args[:version]}, endpoint, action).perform
    end

    private

    def action
      (args[:action] == 'update') ? :PUT : :DELETE
    end

    def endpoint
      CHANNEL_URL + ENDPOINTS[:credential] % { id: args[:credential_id] }
    end
  end
end

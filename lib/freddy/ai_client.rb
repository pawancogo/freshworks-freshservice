# frozen_string_literal: true

module Freddy
  class AiClient
    def initialize(payload: nil, url: nil)
      @payload = payload
      @url = url
    end

    def call
      http_call
    end

    private

    def http_call
      VirtualAgent::FreddyProxy.new(
        request_method: :post,
        url: @url,
        headers: headers,
        body: @payload,
        handler_type: :freddy
      ).call
    end

    def headers
      {
        'authorization' => authorization,
        'Content-Type' => 'application/json',
        'x-request-id' => Thread.current[:message_uuid],
        'account-id' => Account.current.id
      }
    end

    def authorization
      "Bearer #{Freddy.jwt_token}"
    end
  end
end

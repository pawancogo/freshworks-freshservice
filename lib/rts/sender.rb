# frozen_string_literal: true
module Rts
  class Sender
    RTS_SERVICE_NAME = "freshservice"

    def initialize(context:, message:)
      @channel_name = context[:channel_name]
      @ti = context[:ti]
      @context_type = context[:context_type]
      @body = message
    end

    def call
      @response = RtsProxy.new(**rts_proxy_params).call
    end

    private

    def rts_proxy_params
      {
        request_method: :post,
        url: rts_send_message_url,
        headers: headers,
        body: rts_body,
        handler_type: :rts
      }
    end

    def rts_body
      {
        msg: @body.to_json
      }
    end

    def rts_send_message_url
      "#{ConvUiConfig['rts_api_url']}/v1/message/send/#{chatbot_setting.rts_account_id}/#{@channel_name}?serviceId=#{RTS_SERVICE_NAME}&ti=#{@ti}"
    end

    def headers
      { 'Content-Type': 'application/json', 'token': jwt_token }
    end

    def chatbot_setting
      @chatbot_setting ||= Account.current.chatbot_setting
    end

    def jwt_payload
      user_id = (User.current ? User.current.id : Account.current.system_user_from_cache.id).to_s
      {
        accId: chatbot_setting.rts_account_id,
        userId: "gen-ai-#{@context_type}-#{user_id}",
        exp: expiry_time
      }
    end

    def expiry_time
      expiry_time = Time.zone.now + 1.day
      (expiry_time.to_f * 1000).to_i.to_s # must be in milli_sec
    end

    def jwt_token
      JWT.encode(jwt_payload, chatbot_setting.rts_key)
    end
  end
end
